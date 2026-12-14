/*
* ModSecurity for Apache 2.x, http://www.modsecurity.org/
* Copyright (c) 2004-2013 Trustwave Holdings, Inc. (http://www.trustwave.com/)
*
* You may not use this file except in compliance with
* the License.  You may obtain a copy of the License at
*
*     http://www.apache.org/licenses/LICENSE-2.0
*
* If any of the files related to licensing are missing or if you have any
* other questions related to licensing please contact Trustwave Holdings, Inc.
* directly using the email address security@modsecurity.org.
*/

#include "msc_gsb.h"

/* Tells whether hash is 32 lower-case hex characters, the form verify_gsb()
 * looks up (bytes2hex() writes lower case): any other entry can never match.
 */
static int gsb_is_hash(const char *hash)
{
    int i;

    for (i = 0; i < 32; i++) {
        if (!(((hash[i] >= '0') && (hash[i] <= '9'))
            || ((hash[i] >= 'a') && (hash[i] <= 'f'))))
        {
            return 0;
        }
    }

    return (hash[32] == '\0');
}

/* Pool cleanup: frees the database buffer when the table that points into
 * it goes away with the configuration pool.
 */
static apr_status_t gsb_db_buffer_free(void *data)
{
    free(data);
    return APR_SUCCESS;
}

/** \brief Load GSB database
 *
 * \param dcfg Pointer to directory configuration
 * \param error_msg Error message
 *
 * \retval 1 On Success
 * \retval 0 On Fail
 */
static int gsb_db_create(directory_config *dcfg, char **error_msg)
{
    char errstr[1024];
    apr_pool_t *mp = dcfg->mp;
    gsb_db *gsb = dcfg->gsb;
    apr_int32_t wanted = APR_FINFO_SIZE;
    apr_finfo_t finfo;
    apr_status_t rc;
    apr_size_t nbytes;
    char *buf = NULL, *p = NULL, *savedptr = NULL;
    char *op = NULL;
    int added = 0, removed = 0, ignored = 0;

    if ((rc = apr_file_open(&gsb->db, gsb->dbfn, APR_READ, APR_OS_DEFAULT, mp)) != APR_SUCCESS) {
        *error_msg = apr_psprintf(mp, "Could not open gsb database \"%s\": %s", gsb->dbfn, apr_strerror(rc, errstr, 1024));
        return 0;
    }

    if ((rc = apr_file_info_get(&finfo, wanted, gsb->db)) != APR_SUCCESS)  {
        *error_msg = apr_psprintf(mp, "Could not get gsb database file information \"%s\": %s", gsb->dbfn, apr_strerror(rc, errstr, 1024));
        apr_file_close(gsb->db);
        return 0;
    }

    /* finfo.size is an apr_off_t (64-bit with large file support and on
     * Windows), while malloc() and apr_file_read_full() take a size_t: on a
     * 32-bit build a larger file would be truncated to a smaller buffer and a
     * partial read. Refuse such a file instead.
     */
    if (finfo.size < 0)   {
        *error_msg = apr_psprintf(mp, "Could not load gsb database \"%s\": invalid file size", gsb->dbfn);
        apr_file_close(gsb->db);
        return 0;
    }

    if ((apr_uint64_t)finfo.size >= (apr_uint64_t)((apr_size_t)-1))   {
        *error_msg = apr_psprintf(mp, "Could not load gsb database \"%s\": file is too large", gsb->dbfn);
        apr_file_close(gsb->db);
        return 0;
    }

    /* The hash table keeps pointers into the buffer as its keys, so the
     * buffer must live as long as the table: it is freed by a cleanup of the
     * configuration pool, which the table comes from. malloc() rather than
     * apr_palloc(): it returns NULL instead of aborting when the file is too
     * large to allocate, and the memory goes back to libc when the pool is
     * cleared (for example on a graceful restart).
     */
    buf = (char *)malloc((apr_size_t)finfo.size + 1);

    if (buf == NULL)   {
        *error_msg = apr_psprintf(mp, "Could not alloc memory for gsb data");
        apr_file_close(gsb->db);
        return 0;
    }

    apr_pool_cleanup_register(mp, buf, gsb_db_buffer_free, apr_pool_cleanup_null);

    rc = apr_file_read_full(gsb->db, buf, (apr_size_t)finfo.size, &nbytes);

    if (rc != APR_SUCCESS)   {
        *error_msg = apr_psprintf(mp, "Could not read gsb database \"%s\": %s", gsb->dbfn, apr_strerror(rc, errstr, 1024));
        apr_file_close(gsb->db);
        return 0;
    }

    buf[nbytes] = '\0';

    gsb->gsb_table = apr_hash_make(dcfg->mp);

    if (gsb->gsb_table == NULL)   {
        *error_msg = apr_psprintf(mp, "Could not alloc memory for gsb table");
        apr_file_close(gsb->db);
        return 0;
    }

    /* Entries are separated by TAB only. The 32 lower-case hex characters
     * after the first "+" or "-" of an entry must end it, so a CR or LF after
     * them (for example a newline at the end of the file) makes the entry
     * longer and it is ignored, as is an entry in upper case. The numbers of
     * entries loaded and ignored are logged below.
     */
    p = apr_strtok(buf,"\t",&savedptr);

    while (p != NULL)   {

        int used = 0;

        op = strchr(p,'+');

        if(op != NULL)   {
            char *hash = ++op;
            if(gsb_is_hash(hash))   {
                apr_hash_set(gsb->gsb_table, hash, APR_HASH_KEY_STRING, "malware");
                added++;
                used = 1;
            }
        }

        op = strchr(p,'-');

        if(op != NULL)   {
            char *hash = ++op;
            if(gsb_is_hash(hash))   {
                if (apr_hash_get(gsb->gsb_table, hash, APR_HASH_KEY_STRING) != NULL) {
                    apr_hash_set(gsb->gsb_table, hash, APR_HASH_KEY_STRING, NULL);
                    removed++;
                }
                used = 1;
            }
        }

        if (!used) ignored++;

        p = apr_strtok(NULL,"\t",&savedptr);
    }

    apr_file_close(gsb->db);

    /* A file in another format (one entry per line, upper-case hex) loads
     * nothing that can match, and @gsbLookup then matches nothing: warn at
     * startup when an entry was ignored, which such a file always has. An
     * empty table alone is not reported: a file of "-" entries only, or one
     * whose "+" entries are all removed later, is valid. A file without
     * problems is not reported: while the configuration is read, httpd
     * prints a notice whatever the LogLevel and drops anything below a
     * warning.
     */
    if (ignored > 0) {
        ap_log_perror(APLOG_MARK, APLOG_WARNING, 0, mp,
            "ModSecurity: gsb database \"%s\": %d entries ignored (not \"+\" or \"-\" "
            "and 32 lower-case hex characters, separated by TAB); "
            "%u in the table (%d added, %d removed).",
            gsb->dbfn, ignored, apr_hash_count(gsb->gsb_table), added, removed);
    }

    return 1;
}


/** \brief Init GSB database
 *
 * \param dcfg Pointer to directory configuration
 * \param dbfn Database filename
 * \param error_msg Error message
 *
 * \retval gsb_db_create On Success
 * \retval -1 On Fail
 */
int gsb_db_init(directory_config *dcfg, const char *dbfn, char **error_msg)
{

    *error_msg = NULL;

    if ((dcfg->gsb == NULL) || (dcfg->gsb == NOT_SET_P)) {
        dcfg->gsb = apr_pcalloc(dcfg->mp, sizeof(gsb_db));
        if (dcfg->gsb == NULL)  {
            *error_msg = "Could not allocate memory for gsb database";
            return -1;
        }
    }

    dcfg->gsb->db = NULL;
    dcfg->gsb->dbfn = apr_pstrdup(dcfg->mp, dbfn);

    return gsb_db_create(dcfg, error_msg);
}

