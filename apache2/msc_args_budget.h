/*
* ModSecurity for Apache 2.x, http://www.modsecurity.org/
* Copyright (c) 2026 OWASP Foundation.  All Rights Reserved.
*
* You may not use this file except in compliance with
* the License.  You may obtain a copy of the License at
*
*     http://www.apache.org/licenses/LICENSE-2.0
*/

#ifndef _MSC_ARGS_BUDGET_H_
#define _MSC_ARGS_BUDGET_H_

#include <apr.h>
#include <apr_pools.h>

#include "msc_release.h"

/* Budget for the argument names and values that the JSON and XML body
 * processors build, see msc_args_budget_init() in msc_util.c.
 */
typedef struct msc_args_budget msc_args_budget;

struct msc_args_budget {
    apr_size_t body_len;      /* body bytes handed to the parser */
    apr_size_t expected_len;  /* body bytes announced by Content-Length */
    apr_size_t factor;        /* SecRequestBodyArgumentsBytesFactor */
    apr_size_t floor;         /* SecRequestBodyArgumentsBytesFloor */
    apr_size_t used;          /* bytes of names and values built */
    int exceeded;             /* a charge did not fit */
};

void DSOLOCAL msc_args_budget_init(msc_args_budget *budget,
    apr_off_t content_length, long int body_limit, long int no_files_limit,
    long int factor, long int floor);

void DSOLOCAL msc_args_budget_add_body(msc_args_budget *budget, apr_size_t len);

int DSOLOCAL msc_args_budget_charge(msc_args_budget *budget,
    apr_size_t name_len, apr_size_t value_len);

char DSOLOCAL *msc_args_budget_message(apr_pool_t *mp,
    const msc_args_budget *budget);

#endif
