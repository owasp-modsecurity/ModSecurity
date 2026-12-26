dnl Check for CURL Libraries
dnl CHECK_CURL(ACTION-IF-FOUND [, ACTION-IF-NOT-FOUND])
dnl Sets:
dnl  CURL_CFLAGS
dnl  CURL_LDADD
dnl  CURL_LIBS

AC_DEFUN([CHECK_CURL],
[dnl

CURL_CONFIG=""
CURL_VERSION=""
CURL_CPPFLAGS=""
CURL_CFLAGS=""
CURL_LDFLAGS=""
CURL_LDADD=""
CURL_LIBS=""
CURL_MIN_VERSION="7.34.0"
curl_path=""

AC_ARG_WITH(
    curl,
    [AS_HELP_STRING([--with-curl=PATH],[Path to curl prefix or config script])],
    [test_paths="${with_curl}"],
    [test_paths="/usr/local/libcurl /usr/local/curl /usr/local /opt/libcurl /opt/curl /opt /usr"])

AC_MSG_CHECKING([for libcurl config script])

for x in ${test_paths}; do
    dnl # Determine if the script was specified and use it directly
    if test ! -d "$x" -a -e "$x"; then
        CURL_CONFIG=$x
        curl_path="no"
        break
    fi

    dnl # Try known config script names/locations
    for CURL_CONFIG in curl-config; do
        if test -e "${x}/bin/${CURL_CONFIG}"; then
            curl_path="${x}/bin"
            break
        elif test -e "${x}/${CURL_CONFIG}"; then
            curl_path="${x}"
            break
        else
            curl_path=""
        fi
    done
    if test -n "$curl_path"; then
        break
    fi
done

if test -n "${curl_path}"; then
    if test "${curl_path}" != "no"; then
        CURL_CONFIG="${curl_path}/${CURL_CONFIG}"
    fi
    AC_MSG_RESULT([${CURL_CONFIG}])
    CURL_VERSION=`${CURL_CONFIG} --version | sed 's/^[[^0-9]][[^[:space:]]][[^[:space:]]]*[[[:space:]]]*//' | tr '\r\n' ' '`
    if test "$verbose_output" -eq 1; then AC_MSG_NOTICE(curl VERSION: $CURL_VERSION); fi
    CURL_CFLAGS="`${CURL_CONFIG} --cflags`"
    if test "$verbose_output" -eq 1; then AC_MSG_NOTICE(curl CFLAGS: $CURL_CFLAGS); fi
    CURL_LIBS="`${CURL_CONFIG} --libs`"
    CURL_LDADD="${CURL_LIBS}"
    if test "$verbose_output" -eq 1; then AC_MSG_NOTICE(curl LDADD: $CURL_LIBS); fi

    dnl # Check version is ok
    AC_MSG_CHECKING([if libcurl is at least v${CURL_MIN_VERSION}])
    curl_min_ver=`echo ${CURL_MIN_VERSION} | awk -F. '{print (\$ 1 * 1000000) + (\$ 2 * 1000) + \$ 3}'`
    curl_ver=`echo ${CURL_VERSION} | awk -F. '{print (\$ 1 * 1000000) + (\$ 2 * 1000) + \$ 3}'`
    curl_usable=no
    if test "$curl_min_ver" -le "$curl_ver"; then
        AC_MSG_RESULT([yes, $CURL_VERSION])

        AC_MSG_CHECKING([whether libcurl's HTTPS API can be linked])
        modsec_curl_save_CPPFLAGS="$CPPFLAGS"
        modsec_curl_save_LIBS="$LIBS"
        CPPFLAGS="$CURL_CFLAGS $CPPFLAGS"
        LIBS="$CURL_LIBS $LIBS"
        AC_LINK_IFELSE([AC_LANG_PROGRAM([[#include <curl/curl.h>
#if LIBCURL_VERSION_NUM < 0x072200
#error libcurl headers are older than 7.34.0
#endif
        ]], [[
            CURL *curl = curl_easy_init();
            if (curl) {
                curl_easy_setopt(curl, CURLOPT_SSLVERSION, (long)CURL_SSLVERSION_TLSv1_2);
#if LIBCURL_VERSION_NUM >= 0x075500
                curl_easy_setopt(curl, CURLOPT_PROTOCOLS_STR, "https");
#else
                curl_easy_setopt(curl, CURLOPT_PROTOCOLS, (long)CURLPROTO_HTTPS);
#endif
                curl_easy_cleanup(curl);
            }
        ]])], [curl_usable=yes])
        CPPFLAGS="$modsec_curl_save_CPPFLAGS"
        LIBS="$modsec_curl_save_LIBS"
        AC_MSG_RESULT([$curl_usable])
    else
        AC_MSG_RESULT([no, $CURL_VERSION])
        AC_MSG_NOTICE([NOTE: curl library may be too old])
    fi

    if test "$curl_usable" = yes; then
        CURL_CFLAGS="$CURL_CFLAGS -DWITH_CURL"

        dnl # Check/warn if GnuTLS is used
        AC_MSG_CHECKING([if libcurl is linked with gnutls])
        curl_uses_gnutls=`echo ${CURL_LIBS} | grep gnutls | wc -l`
        if test "$curl_uses_gnutls" -ne 0; then
            AC_MSG_RESULT([yes])
            AC_MSG_NOTICE([NOTE: curl linked with gnutls may be buggy, openssl recommended])
            CURL_USES_GNUTLS=yes
        else
            AC_MSG_RESULT([no])
            CURL_USES_GNUTLS=no
        fi
    else
        CURL_VERSION=""
        CURL_CFLAGS=""
        CURL_LIBS=""
        CURL_LDADD=""
    fi

else
    AC_MSG_RESULT([no])
fi

AC_SUBST(CURL_CONFIG)
AC_SUBST(CURL_VERSION)
AC_SUBST(CURL_CPPFLAGS)
AC_SUBST(CURL_CFLAGS)
AC_SUBST(CURL_LDFLAGS)
AC_SUBST(CURL_LDADD)
AC_SUBST(CURL_USES_GNUTLS)

if test -z "${CURL_VERSION}"; then
  AC_MSG_NOTICE([*** curl library not found.])
  ifelse([$2], , AC_MSG_NOTICE([NOTE: curl library is only required for building mlogc]), $2)
else
  AC_MSG_NOTICE([using curl v${CURL_VERSION}])
  ifelse([$1], , , $1) 
fi 
])
