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

#ifndef _MSC_XML_H_
#define _MSC_XML_H_

typedef struct xml_data xml_data;

#include "modsecurity.h"
#include <libxml/xmlschemas.h>
#include <libxml/xpath.h>
#include <libxml/SAX2.h>

#include "msc_args_budget.h"

/* Structures */

/* one open element: where its text starts in the currval buffer, and
 * whether it has a child element */
struct msc_xml_text {
    size_t               start;
    int                  has_child;
};

typedef struct msc_xml_text msc_xml_text;

struct msc_xml_parser_state {
    /* one msc_xml_text per open element */
    apr_array_header_t * text_stack;
    unsigned int         depth;
    char               * currpath;
    char               * currval;
    size_t               currpathbufflen;
    size_t               currvalbufflen;
    /* allocated sizes of the currpath and currval buffers */
    size_t               currpathbuffsize;
    size_t               currvalbuffsize;
    apr_pool_t         * mp;
};

typedef struct msc_xml_parser_state msc_xml_parser_state;

struct xml_data {
    xmlSAXHandler           *sax_handler;
    xmlParserCtxtPtr        parsing_ctx;
    xmlDocPtr               doc;

    unsigned int            well_formed;

    /* set when the body has a DTD internal subset (refused) */
    unsigned int            dtd_rejected;

    /* error reporting and XML array flag */
    char                   *xml_error;

    /* name (escaped) of the first entity reference the ARGS parser could
     * not resolve, NULL if none */
    char                   *unresolved_entity;

    /* additional parser context for arguments */
    xmlParserCtxtPtr        parsing_ctx_arg;
    /* parser state for SAX parser */
    msc_xml_parser_state    *xml_parser_state;

    /* the first bytes of the body, for the encoding check */
    unsigned char           head[4];
    unsigned int            head_len;
    /* bytes of argument names and values, see msc_args_budget_charge() */
    msc_args_budget         args_budget;
};

/* Functions */

int DSOLOCAL xml_init(modsec_rec *msr, char **error_msg);

int DSOLOCAL xml_process_chunk(modsec_rec *msr, const char *buf,
    unsigned int size, char **error_msg);

int DSOLOCAL xml_complete(modsec_rec *msr, char **error_msg);

apr_status_t DSOLOCAL xml_cleanup(modsec_rec *msr);

#endif
