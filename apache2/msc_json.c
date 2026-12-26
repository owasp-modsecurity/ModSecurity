/*
 * ModSecurity for Apache 2.x, http://www.modsecurity.org/
 * Copyright (c) 2004-2022 Trustwave Holdings, Inc. (http://www.trustwave.com/)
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

#include "msc_json.h"

#ifdef WITH_YAJL

/**
 * Writes the keys of the open containers, separated by '.', to dst and
 * returns the position after them. At most max bytes are written (the
 * whole prefix is msr->json->prefix_len bytes).
 */
static char *json_copy_prefix(modsec_rec *msr, char *dst, apr_size_t max)
{
    const json_container *open =
        (const json_container *) msr->json->container_stack->elts;
    int i;

    for (i = 0; (i < msr->json->container_stack->nelts) && (max > 0); i++) {
        apr_size_t len = open[i].key_len;

        if (i > 0) {
            *dst++ = '.';
            max--;
        }
        if (len > max) len = max;
        memcpy(dst, open[i].key, len);
        dst += len;
        max -= len;
    }

    return dst;
}

/**
 * Returns 1 if prefix_len + 1 + key_len + 1 (a name with its separator and
 * NUL) fits in apr_size_t, 0 otherwise. The prefix is not stored, so its
 * length can grow past what was ever allocated (keys times nesting depth).
 */
static int json_name_fits(apr_size_t prefix_len, apr_size_t key_len)
{
    const apr_size_t max = ~((apr_size_t) 0);

    return (prefix_len <= max - 2) && (key_len <= max - 2 - prefix_len);
}

/**
 * Sets the request body error used when a name would not fit in apr_size_t.
 */
static int json_name_too_long(modsec_rec *msr)
{
    msr->msc_reqbody_error = 1;
    msr->json->yajl_error = (unsigned char *) apr_pstrdup(msr->mp,
        "JSON argument name too long");

    return 0;
}

const char *base_offset=NULL;

/**
 * Counts name_len + value_len bytes of an argument against the budget (see
 * msc_args_budget_charge()). Returns 0, and records the error, if the
 * budget is exceeded; the caller then stops the parse by returning 0 to
 * yajl.
 */
static int json_args_budget_charge(modsec_rec *msr, apr_size_t name_len,
    apr_size_t value_len)
{
    if (msc_args_budget_charge(&msr->json->args_budget, name_len, value_len)) {
        return 1;
    }
    msr->msc_reqbody_error = 1;
    msr->json->yajl_error = msc_args_budget_message(msr->mp,
        &msr->json->args_budget);
    if (msr->txcfg->debuglog_level >= 4) {
        msr_log(msr, 4, "JSON: %s", msr->json->yajl_error);
    }

    return 0;
}

int json_add_argument(modsec_rec *msr, const char *value, unsigned length)
{
    assert(msr != NULL);
    assert(msr->json != NULL);
    msc_arg *arg = (msc_arg *) NULL;
    apr_size_t key_len = 0;
    apr_size_t name_len = 0;
    char *name = (char *) NULL;
    char *end = (char *) NULL;

    /**
     * If we do not have a prefix, we cannot create a variable name
     * to reference this argument; for now we simply ignore these
     */
    if (!msr->json->current_key) {
        msr->json->current_key = "";
        msr->json->current_key_len = 0;
    }

    arg = (msc_arg *) apr_pcalloc(msr->mp, sizeof(msc_arg));

    /**
     * Argument name is 'prefix + current_key', where the prefix is made of the
     * keys of the open containers; top-level values have no prefix. The name
     * is the only place where the prefix is built. Its length is known
     * before it is built, and every name repeats the keys of all its
     * parents, so it is counted against the budget first.
     */
    key_len = msr->json->current_key_len;
    if (msr->json->container_stack->nelts > 0) {
        if (!json_name_fits(msr->json->prefix_len, key_len)) {
            return json_name_too_long(msr);
        }
        name_len = msr->json->prefix_len + 1 + key_len;
    }
    else {
        name_len = key_len;
    }
    if (!json_args_budget_charge(msr, name_len, length)) {
        return 0;
    }

    name = apr_palloc(msr->mp, name_len + 1);
    end = name;
    if (msr->json->container_stack->nelts > 0) {
        end = json_copy_prefix(msr, end, msr->json->prefix_len);
        *end++ = '.';
    }
    memcpy(end, msr->json->current_key, key_len);
    end[key_len] = '\0';
    arg->name = name;
    arg->name_len = name_len;

    /**
     * Argument value is copied from the provided string
     */
    arg->value = apr_pstrmemdup(msr->mp, value, length);
    arg->value_len = length;
    arg->value_origin_len = length;
    arg->value_origin_offset = value-base_offset;
    arg->origin = "JSON";

    if (msr->txcfg->debuglog_level >= 9) {
        msr_log(msr, 9, "Adding JSON argument '%s' with value '%s'",
            arg->name, arg->value);
    }
    if (apr_table_elts(msr->arguments)->nelts >= msr->txcfg->arguments_limit) {
        if (msr->txcfg->debuglog_level >= 4) {
            msr_log(msr, 4, "Skipping request argument, over limit (%s): name \"%s\", value \"%s\"",
                    arg->origin, log_escape_ex(msr->mp, arg->name, arg->name_len),
                    log_escape_ex(msr->mp, arg->value, arg->value_len));
        }
        msr->msc_reqbody_error = 1;
        msr->json->yajl_error = apr_psprintf(msr->mp, "More than %ld JSON keys", msr->txcfg->arguments_limit);
        return 0;
    }

    arg->marked_for_sanitization = 0;
    apr_table_addn(msr->arguments,
        log_escape_nq_ex(msr->mp, arg->name, arg->name_len), (void *) arg);

    return 1;
}

/**
 * yajl callback functions
 * For more information on the function signatures and order, check
 * http://lloyd.github.com/yajl/yajl-1.0.12/structyajl__callbacks.html
 */

/**
 * Callback for hash key values; we use those to define the variable names
 * under ARGS. Whenever we reach a new key, we update the current key value.
 */
static int yajl_map_key(void *ctx, const unsigned char *key, size_t length)
{
    modsec_rec *msr = (modsec_rec *) ctx;
    assert(msr != NULL);
    assert(msr->json != NULL);
    unsigned char *safe_key = (unsigned char *) NULL;

    /**
     * yajl does not provide us with null-terminated strings, but
     * rather expects us to copy the data from the key up to the
     * length informed; we create a standalone null-termined copy
     * in safe_key
     */
    safe_key = apr_pstrndup(msr->mp, key, length);

    if (msr->txcfg->debuglog_level >= 9) {
        msr_log(msr, 9, "New JSON hash key '%s'", safe_key);
    }

    /**
     * TODO: How do we free the previously string value stored here?
     */
    msr->json->current_key = safe_key;
    /* not length: the name ends at a NUL that the key may contain */
    msr->json->current_key_len = strlen((const char *) safe_key);

    return 1;
}

/**
 * Callback for null values
 *
 * TODO: Is there a way to define true null parameter values instead of
 * empty values?
 */
static int yajl_null(void *ctx)
{
    modsec_rec *msr = (modsec_rec *) ctx;
    assert(msr != NULL);

    return json_add_argument(msr, "", 0);
}

/**
 * Callback for boolean values
 */
static int yajl_boolean(void *ctx, int value)
{
    modsec_rec *msr = (modsec_rec *) ctx;
    assert(msr != NULL);

    if (value) {
        return json_add_argument(msr, "true", strlen("true"));
    }
    else {
        return json_add_argument(msr, "false", strlen("false"));
    }
}

/**
 * Callback for string values
 */
static int yajl_string(void *ctx, const unsigned char *value, size_t length)
{
    modsec_rec *msr = (modsec_rec *) ctx;
    assert(msr != NULL);

    return json_add_argument(msr, value, length);
}

/**
 * Callback for numbers; YAJL can use separate callbacks for integers/longs and
 * float/double values, but since we are not interested in using the numeric
 * values here, we use a generic handler which uses numeric strings
 */
static int yajl_number(void *ctx, const char *value, size_t length)
{
    modsec_rec *msr = (modsec_rec *) ctx;
    assert(msr != NULL);

    return json_add_argument(msr, value, length);
}

/**
 * A new container (hash or array) labeled with the current key is being
 * created: the current key is pushed on the container stack, together with
 * the prefix length of the enclosing container, so that the matching end
 * callback can restore both.
 *
 * The prefix itself is not kept as a string: an array inherits the key of
 * its parent, so a string would repeat a long key once per nesting level and
 * be copied at every container boundary. Each start or end does a fixed
 * amount of work (the length of the current key is kept with it), and the
 * prefix is only written out into the name of an argument
 * (json_add_argument()). It is never searched for a separator, as
 * a key may itself contain '.'.
 */
static int json_container_start(modsec_rec *msr)
{
    json_container *open = (json_container *) NULL;
    apr_size_t key_len = msr->json->current_key_len;

    /**
     * Top-level hash keys do not have separators in the variable name
     */
    apr_size_t sep = (msr->json->container_stack->nelts > 0) ? 1 : 0;

    if (!json_name_fits(msr->json->prefix_len, key_len)) {
        return json_name_too_long(msr);
    }

    open = (json_container *) apr_array_push(msr->json->container_stack);
    open->key = msr->json->current_key;
    open->key_len = key_len;
    open->prefix_len = msr->json->prefix_len;
    msr->json->prefix_len += sep + key_len;

    msr->json->current_depth++;
    if (msr->json->current_depth > msr->txcfg->reqbody_json_depth_limit) {
        msr->json->depth_limit_exceeded = 1;
        return 0;
    }

    if (msr->txcfg->debuglog_level >= 9) {
        /* msr_log() keeps about 1 KB of a message anyway */
        apr_size_t len = (msr->json->prefix_len < 1024) ? msr->json->prefix_len : 1024;
        char *prefix = apr_palloc(msr->mp, len + 1);
        *json_copy_prefix(msr, prefix, len) = '\0';
        msr_log(msr, 9, "New JSON hash context (prefix '%s')", prefix);
    }

    return 1;
}

/**
 * The current container is being closed: go back to the prefix and the
 * current key of the enclosing container.
 */
static int json_container_end(modsec_rec *msr)
{
    json_container *open = (json_container *) apr_array_pop(msr->json->container_stack);

    /**
     * A top-level hash is not on the stack, so there is nothing to restore
     */
    if (open == NULL) return 1;

    msr->json->prefix_len = open->prefix_len;
    msr->json->current_key = open->key;
    msr->json->current_key_len = open->key_len;
    msr->json->current_depth--;

    return 1;
}

static int yajl_start_array(void *ctx) {
    modsec_rec *msr = (modsec_rec *) ctx;
    assert(msr != NULL);
    assert(msr->json != NULL);

    /**
     * A top-level array has no key; its values are labeled 'array'
     */
    if (!msr->json->current_key) {
        msr->json->current_key = apr_pstrdup(msr->mp, "array");
        msr->json->current_key_len = strlen("array");
    }

    return json_container_start(msr);
}


static int yajl_end_array(void *ctx) {
    modsec_rec *msr = (modsec_rec *) ctx;
    assert(msr != NULL);
    assert(msr->json != NULL);

    return json_container_end(msr);
}

/**
 * Callback for a new hash, which indicates a new subtree, labeled as the current
 * argument name, is being created
 */
static int yajl_start_map(void *ctx)
{
    modsec_rec *msr = (modsec_rec *) ctx;
    assert(msr != NULL);
    assert(msr->json != NULL);

    /**
     * If we do not have a current_key, this is a top-level hash, so we do not
     * need to do anything
     */
    if (!msr->json->current_key) return 1;

    return json_container_start(msr);
}

/**
 * Callback for end hash, meaning the current subtree is being closed, and that
 * we should go back to the parent variable label
 */
static int yajl_end_map(void *ctx)
{
    modsec_rec *msr = (modsec_rec *) ctx;
    assert(msr != NULL);
    assert(msr->json != NULL);

    return json_container_end(msr);
}

/**
 * Initialise JSON parser.
 */
int json_init(modsec_rec *msr, char **error_msg) {
    assert(msr != NULL);
    assert(error_msg != NULL);
    /**
     * yajl configuration and callbacks
     */
    static yajl_callbacks callbacks = {
        yajl_null,
        yajl_boolean,
        NULL /* yajl_integer  */,
        NULL /* yajl_double */,
        yajl_number,
        yajl_string,
        yajl_start_map,
        yajl_map_key,
        yajl_end_map,
        yajl_start_array,
        yajl_end_array
    };

    *error_msg = NULL;

    msr_log(msr, 4, "JSON parser initialization");
    msr->json = apr_pcalloc(msr->mp, sizeof(json_data));
    if (msr->json == NULL) return -1;

    /**
     * Prefix and current key are initially empty; no container is open
     */
    msr->json->prefix_len = 0;
    msr->json->current_key = (unsigned char *) NULL;
    msr->json->current_key_len = 0;
    msr->json->container_stack = apr_array_make(msr->mp, 16, sizeof(json_container));
    if (msr->json->container_stack == NULL) return -1;

    msr->json->current_depth = 0;
    msr->json->depth_limit_exceeded = 0;
    msc_args_budget_init(&msr->json->args_budget, msr->request_content_length,
        msr->txcfg->reqbody_limit, msr->txcfg->reqbody_no_files_limit,
        msr->txcfg->reqbody_args_bytes_factor,
        msr->txcfg->reqbody_args_bytes_floor);
    msr->json->pending = NULL;
    msr->json->pending_len = 0;
    msr->json->pending_alloc = 0;
    msr->json->pending_size = JSON_FEED_SIZE;

    /**
     * yajl initialization
     *
     * yajl_parser_config definition:
     * http://lloyd.github.io/yajl/yajl-2.0.1/yajl__parse_8h.html#aec816c5518264d2ac41c05469a0f986c
     *
     * TODO: make UTF8 validation optional, as it depends on Content-Encoding
     */
    if (msr->txcfg->debuglog_level >= 9) {
        msr_log(msr, 9, "yajl JSON parsing callback initialization");
    }
    msr->json->handle = yajl_alloc(&callbacks, NULL, msr);
    yajl_config(msr->json->handle, yajl_allow_partial_values, 0);

    return 1;
}

/**
 * Hand one piece of data to yajl.
 */
static int json_feed(modsec_rec *msr, const char *buf, apr_size_t size, char **error_msg) {
    assert(msr != NULL);
    assert(msr->json != NULL);
    assert(error_msg != NULL);
    *error_msg = NULL;
    base_offset=buf;

    if (msr->txcfg->debuglog_level >= 9) {
        msr_log(msr, 9, "JSON: Parsing %" APR_SIZE_T_FMT " bytes.", size);
    }

    msc_args_budget_add_body(&msr->json->args_budget, size);

    /* Feed our parser and catch any errors */
    msr->json->status = yajl_parse(msr->json->handle, buf, size);
    if (msr->json->status != yajl_status_ok) {
	if (msr->json->depth_limit_exceeded) {
           *error_msg = "JSON depth limit exceeded";
	} else {
        if (msr->json->yajl_error) *error_msg = msr->json->yajl_error;
        else {
             char* yajl_err = yajl_get_error(msr->json->handle, 0, buf, size);
             *error_msg = apr_pstrdup(msr->mp, yajl_err);
             yajl_free_error(msr->json->handle, yajl_err);
        }
	}
        return -1;
    }

    return 1;
}

/**
 * Feed one chunk of data to the JSON parser.
 *
 * yajl keeps an unfinished token in its own buffer and lexes it again from
 * its first byte on every call, so the size of the chunks (which the client
 * controls, e.g. with Transfer-Encoding: chunked) must not decide how often
 * it is called. The input is gathered and handed on in pieces: the first
 * one has JSON_FEED_SIZE bytes and each following one is twice as large,
 * so a token of N bytes is lexed again about 2*N bytes in all (a fixed
 * piece size would still make that grow with N squared). The buffer grows
 * with the input it holds (doubling from JSON_FEED_SIZE up to the piece
 * size, so the copying stays linear too) and is freed once its piece has
 * been parsed.
 * If growing it fails, the buffer is kept as it was; json_cleanup() frees
 * it.
 * json_process_flush() parses whatever is left.
 */
int json_process_chunk(modsec_rec *msr, const char *buf, unsigned int size, char **error_msg) {
    assert(msr != NULL);
    assert(msr->json != NULL);
    assert(error_msg != NULL);
    json_data *json = msr->json;

    *error_msg = NULL;

    while (size > 0) {
        apr_size_t n;

        if (json->pending_len == json->pending_alloc) {
            /* Grow the buffer (pending_len < pending_size here): double
             * it, starting at JSON_FEED_SIZE, up to the piece size.
             */
            apr_size_t alloc = json->pending_size;
            char *p;

            if (json->pending_alloc == 0) {
                if (alloc > JSON_FEED_SIZE) alloc = JSON_FEED_SIZE;
            } else if (json->pending_alloc <= alloc / 2) {
                alloc = json->pending_alloc * 2;
            }

            p = realloc(json->pending, alloc);
            if (p == NULL) {
                /* Handing the chunk on as it is would bring back the
                 * cost this buffer avoids; fail instead.
                 */
                *error_msg = apr_psprintf(msr->mp, "Failed to allocate %" APR_SIZE_T_FMT
                    " bytes for JSON input", alloc);
                return -1;
            }
            json->pending = p;
            json->pending_alloc = alloc;
        }

        n = json->pending_alloc - json->pending_len;
        if (n > size) n = size;
        memcpy(json->pending + json->pending_len, buf, n);
        json->pending_len += n;
        buf += n;
        size -= n;

        if (json->pending_len == json->pending_size) {
            int rc = json_feed(msr, json->pending, json->pending_len, error_msg);

            /* The next piece is twice as large; its buffer is only
             * allocated once more input arrives.
             */
            free(json->pending);
            json->pending = NULL;
            json->pending_len = 0;
            json->pending_alloc = 0;
            if (json->pending_size <= ((apr_size_t)-1) / 2) {
                json->pending_size *= 2;
            }

            if (rc < 0) return -1;
        }
    }

    return 1;
}

/**
 * Parse the data json_process_chunk() is still holding back. Must be
 * called once the whole body has been received, before json_complete(),
 * and wherever reading the body stops early (request body no files
 * limit exceeded, request body limit, client gone, read error), before
 * any later phase runs. Calling it again is a no-op.
 */
int json_process_flush(modsec_rec *msr, char **error_msg) {
    assert(msr != NULL);
    assert(msr->json != NULL);
    assert(error_msg != NULL);
    apr_size_t size = msr->json->pending_len;
    int rc;

    *error_msg = NULL;

    if (size == 0) return 1;

    rc = json_feed(msr, msr->json->pending, size, error_msg);

    /* yajl keeps no pointer into its input; the buffer is not needed any
     * more (json_process_chunk() allocates a new one if called again).
     */
    free(msr->json->pending);
    msr->json->pending = NULL;
    msr->json->pending_len = 0;
    msr->json->pending_alloc = 0;

    return rc;
}

/**
 * Calls json_process_flush() where reading or storing the body stops, and
 * records a parse error in it as a request body error: msc_reqbody_error is
 * set, msc_reqbody_error_msg is "JSON parsing error: ..." and the message is
 * logged at level 2. Does nothing when there is no JSON processor or an
 * error is already recorded. Returns -1 on a parse error, 1 otherwise.
 */
int json_process_flush_record(modsec_rec *msr) {
    assert(msr != NULL);
    char *my_error_msg = NULL;

    if ((msr->json == NULL) || (msr->msc_reqbody_error != 0)) return 1;

    if (json_process_flush(msr, &my_error_msg) < 0) {
        msr->msc_reqbody_error = 1;
        msr->msc_reqbody_error_msg = apr_psprintf(msr->mp, "JSON parsing error: %s",
            my_error_msg);
        msr_log(msr, 2, "%s", msr->msc_reqbody_error_msg);
        return -1;
    }

    return 1;
}

/**
 * Finalise JSON parsing.
 */
int json_complete(modsec_rec *msr, char **error_msg) {
    assert(msr != NULL);
    assert(msr->json != NULL);
    assert(error_msg != NULL);

    *error_msg = NULL;

    /* Wrap up the parsing process */
    msr->json->status = yajl_complete_parse(msr->json->handle);
    if (msr->json->status == yajl_status_ok) {
        /* yajl_complete_parse() ends the input with a space. A string that
         * follows the complete top-level value and is never closed, e.g.
         * {}"abc, takes the space in, so yajl still waits for the rest of
         * that token and reports success. A newline is whitespace between
         * tokens but is not allowed inside a string: feeding one reports
         * such a tail as trailing garbage. With yajl_allow_partial_values
         * off, success here means the top-level value is complete, so a
         * well-formed document parses as before.
         */
        msr->json->status = yajl_parse(msr->json->handle,
            (const unsigned char *)"\n", 1);
    }
    if (msr->json->status != yajl_status_ok) {
	if (msr->json->depth_limit_exceeded) {
           *error_msg = "JSON depth limit exceeded";
	} else {
           char *yajl_err = yajl_get_error(msr->json->handle, 0, NULL, 0);
           *error_msg = apr_pstrdup(msr->mp, yajl_err);
           yajl_free_error(msr->json->handle, yajl_err);
	}

        return -1;
    }

    return 1;
}

/**
 * Frees the resources used for JSON parsing.
 */
apr_status_t json_cleanup(modsec_rec *msr) {
    assert(msr != NULL);
    assert(msr->json != NULL);
    msr_log(msr, 4, "JSON: Cleaning up JSON results");
    if (msr->json->handle != NULL) {
        yajl_free(msr->json->handle);
        msr->json->handle = NULL;
    }
    free(msr->json->pending);
    msr->json->pending = NULL;
    msr->json->pending_len = 0;
    msr->json->pending_alloc = 0;

    return 1;
}

#endif
