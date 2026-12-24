dnl Check for CURL Libraries
dnl Sets:
dnl  CURL_CFLAGS
dnl  CURL_LDADD
dnl  CURL_LDFLAGS
dnl  CURL_VERSION
dnl  CURL_DISPLAY
dnl  CURL_FOUND

AC_DEFUN([CHECK_CURL], [
MSC_CHECK_LIB([CURL], [libcurl], [curl/curl.h], [curl], [-DWITH_CURL], [7.34.0])

# Check headers and linking even when pkg-config metadata is unavailable.
if test "x${CURL_FOUND}" = "x1"; then
    AC_MSG_CHECKING([whether libcurl 7.34.0 or later can be used])
    msc_curl_save_CPPFLAGS="${CPPFLAGS}"
    msc_curl_save_LDFLAGS="${LDFLAGS}"
    msc_curl_save_LIBS="${LIBS}"
    CPPFLAGS="${CURL_CFLAGS} ${CPPFLAGS}"
    LDFLAGS="${CURL_LDFLAGS} ${LDFLAGS}"
    LIBS="${CURL_LDADD} ${LIBS}"
    AC_LINK_IFELSE([AC_LANG_PROGRAM([[#include <curl/curl.h>
#if LIBCURL_VERSION_NUM < 0x072200
#error libcurl 7.34.0 or later is required
#endif]], [[
        CURL *handle = curl_easy_init();
        curl_easy_setopt(handle, CURLOPT_SSLVERSION, (long) CURL_SSLVERSION_TLSv1_2);
        curl_easy_cleanup(handle);
    ]])], [msc_curl_usable=yes], [msc_curl_usable=no])
    CPPFLAGS="${msc_curl_save_CPPFLAGS}"
    LDFLAGS="${msc_curl_save_LDFLAGS}"
    LIBS="${msc_curl_save_LIBS}"
    AC_MSG_RESULT([${msc_curl_usable}])

    if test "x${msc_curl_usable}" = "xno"; then
        if test -n "${_msc_curl_mandatory}"; then
            AC_MSG_ERROR([libcurl 7.34.0 or later with usable headers and library is required])
        fi
        AC_MSG_WARN([disabling curl support because libcurl 7.34.0 or later could not be used])
        CURL_FOUND=0
        CURL_CFLAGS=""
        CURL_LDADD=""
        CURL_LDFLAGS=""
        CURL_VERSION=""
        CURL_DISPLAY=""
    fi
fi

if test "x${CURL_FOUND}" = "x1"; then
    # Check/warn if GnuTLS is used
    AC_MSG_CHECKING([if libcurl is linked with gnutls])
    _msc_curl_uses_gnutls=`echo ${CURL_LDADD} | grep gnutls | wc -l`
    if test "$_msc_curl_uses_gnutls" -ne 0; then
        AC_MSG_RESULT([yes])
        AC_MSG_NOTICE([NOTE: curl linked with gnutls may be buggy, openssl recommended])
    else
        AC_MSG_RESULT([no])
    fi
fi

]) # AC_DEFUN [CHECK_CURL]
