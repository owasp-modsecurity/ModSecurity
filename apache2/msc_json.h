/*
* ModSecurity for Apache 2.x, http://www.modsecurity.org/
* Copyright (c) 2004-2011 Trustwave Holdings, Inc. (http://www.trustwave.com/)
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

#ifndef _MSC_JSON_H_
#define _MSC_JSON_H_
#ifdef WITH_YAJL

typedef struct json_data json_data;


#include "modsecurity.h"

#include <yajl/yajl_parse.h>

#include "msc_args_budget.h"
//#ifdef WITH_YAJL
//#else


#include "modsecurity.h"

/* Size of the first piece of input handed to yajl; each following piece
 * is twice as large as the one before. Only the last piece handed on
 * (at the end of the body, or where reading the body stops early) can be
 * smaller.
 */
#define JSON_FEED_SIZE 8192

/* Structures */

/* an open container: the key that labels it (also the current key of the
 * enclosing container, restored when it ends) and the prefix length of the
 * enclosing container */
typedef struct json_container {
    const unsigned char *key;
    apr_size_t key_len;
    apr_size_t prefix_len;
} json_container;

struct json_data {
    /* yajl configuration and parser state */
    yajl_handle handle;
    yajl_status status;

    /* error reporting and JSON array flag */
    unsigned char *yajl_error;

    /* the prefix creates the data hierarchy (i.e., 'parent.child.value'):
     * it is the keys of the open containers (container_stack) joined with
     * '.'; it is not stored, only its length */
    apr_size_t prefix_len;
    const unsigned char *current_key;
    apr_size_t current_key_len;    /* strlen(current_key) */

    /* one json_container per open container, in nesting order */
    apr_array_header_t *container_stack;

    long int current_depth;
    int depth_limit_exceeded;

    /* bytes of argument names and values, see msc_args_budget_charge() */
    msc_args_budget args_budget;

    /* input is gathered here before it goes to yajl, see json_process_chunk() */
    char *pending;
    apr_size_t pending_len;    /* bytes held */
    apr_size_t pending_alloc;  /* size of the buffer */
    apr_size_t pending_size;   /* size of the current piece */
};

/* Functions */

int DSOLOCAL json_init(modsec_rec *msr, char **error_msg);

int DSOLOCAL json_process(modsec_rec *msr, const char *buf,
    unsigned int size, char **error_msg);

int DSOLOCAL json_complete(modsec_rec *msr, char **error_msg);

apr_status_t DSOLOCAL json_cleanup(modsec_rec *msr);

int DSOLOCAL json_process_chunk(modsec_rec *msr, const char *buf,
		unsigned int size, char **error_msg);

int DSOLOCAL json_process_flush(modsec_rec *msr, char **error_msg);

int DSOLOCAL json_process_flush_record(modsec_rec *msr);

#endif
#endif
