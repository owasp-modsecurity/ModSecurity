dnl Check for LIBXML2 Libraries
dnl CHECK_LIBXML2(ACTION-IF-FOUND [, ACTION-IF-NOT-FOUND])
dnl Sets:
dnl  LIBXML2_CFLAGS
dnl  LIBXML2_LIBS

AC_DEFUN([CHECK_XML2CONFIG], [

AC_MSG_CHECKING([for libxml2 config script])

for x in $1; do
    dnl # Determine if the script was specified and use it directly
    if test -f "$x" && test -x "$x"; then
        case "$x" in
            */*) LIBXML2_CONFIG=$x ;;
            *) LIBXML2_CONFIG="./$x" ;;
        esac
        libxml2_path="no"
        break
    fi

    dnl # Try known config script names/locations
    for LIBXML2_CONFIG in xml2-config xml-2-config xml-config; do
        if test -f "${x}/bin/${LIBXML2_CONFIG}" && test -x "${x}/bin/${LIBXML2_CONFIG}"; then
            libxml2_path="${x}/bin"
            break
        elif test -f "${x}/${LIBXML2_CONFIG}" && test -x "${x}/${LIBXML2_CONFIG}"; then
            libxml2_path="${x}"
            break
        else
            libxml2_path=""
        fi
    done
    if test -n "$libxml2_path"; then
        break
    fi
done

if test -n "${libxml2_path}"; then
    if test "${libxml2_path}" != "no"; then
        LIBXML2_CONFIG="${libxml2_path}/${LIBXML2_CONFIG}"
    fi
    AC_MSG_RESULT([${LIBXML2_CONFIG}])
    LIBXML2_VERSION=`"${LIBXML2_CONFIG}" --version | sed 's/^[[^0-9]][[^[:space:]]][[^[:space:]]]*[[[:space:]]]*//'`
    if test "$verbose_output" -eq 1; then AC_MSG_NOTICE(xml VERSION: $LIBXML2_VERSION); fi
    LIBXML2_CFLAGS=`"${LIBXML2_CONFIG}" --cflags`
    if test "$verbose_output" -eq 1; then AC_MSG_NOTICE(xml CFLAGS: $LIBXML2_CFLAGS); fi
    LIBXML2_LDADD=`"${LIBXML2_CONFIG}" --libs`
    if test "$verbose_output" -eq 1; then AC_MSG_NOTICE(xml LDADD: $LIBXML2_LDADD); fi

    AC_MSG_CHECKING([if libxml2 is at least v${LIBXML2_MIN_VERSION}])
    libxml2_min_ver=`echo ${LIBXML2_MIN_VERSION} | awk -F. '{print (\$ 1 * 1000000) + (\$ 2 * 1000) + \$ 3}'`
    libxml2_ver=`echo ${LIBXML2_VERSION} | awk -F. '{print (\$ 1 * 1000000) + (\$ 2 * 1000) + \$ 3}'`
    if test "$libxml2_ver" -ge "$libxml2_min_ver"; then
        AC_MSG_RESULT([yes, $LIBXML2_VERSION])
    else
        AC_MSG_RESULT([no, $LIBXML2_VERSION])
        AC_MSG_ERROR([NOTE: libxml2 library must be at least ${LIBXML2_MIN_VERSION}])
    fi

else
    AC_MSG_RESULT([no])
fi
])

AC_DEFUN([CHECK_XMLPKGCONFIG], [
AC_MSG_CHECKING([for libxml2 >= ${LIBXML2_MIN_VERSION} via pkg-config])
if PKG_CONFIG_PATH="${libxml2_pkg_config_path}" ${PKG_CONFIG} --exists "${LIBXML2_PKG_NAME} >= ${LIBXML2_MIN_VERSION}"; then
    LIBXML2_VERSION=`PKG_CONFIG_PATH="${libxml2_pkg_config_path}" ${PKG_CONFIG} --modversion "${LIBXML2_PKG_NAME}"`
    LIBXML2_CFLAGS=`PKG_CONFIG_PATH="${libxml2_pkg_config_path}" ${PKG_CONFIG} --cflags "${LIBXML2_PKG_NAME}"`
    LIBXML2_LDADD=`PKG_CONFIG_PATH="${libxml2_pkg_config_path}" ${PKG_CONFIG} --libs-only-l "${LIBXML2_PKG_NAME}"`
    LIBXML2_LDFLAGS=`PKG_CONFIG_PATH="${libxml2_pkg_config_path}" ${PKG_CONFIG} --libs-only-L --libs-only-other "${LIBXML2_PKG_NAME}"`
    AC_MSG_RESULT([found version ${LIBXML2_VERSION}])
else
    AC_MSG_RESULT([not found])
fi
])

AC_DEFUN([CHECK_LIBXML2], [

AC_ARG_WITH(
    libxml,
    [AS_HELP_STRING([--with-libxml=PATH],[Path to libxml2 prefix or config script])],
    [],
    [with_libxml=yes])

LIBXML2_MIN_VERSION="2.6.29"
LIBXML2_PKG_NAME="libxml-2.0"
LIBXML2_CONFIG=""
LIBXML2_VERSION=""
LIBXML2_CFLAGS=""
LIBXML2_CPPFLAGS=""
LIBXML2_LDADD=""
LIBXML2_LDFLAGS=""
libxml2_pkg_config_path="${PKG_CONFIG_PATH}"

if test "x${with_libxml}" = "xyes"; then
    if test -n "${PKG_CONFIG}"; then
        CHECK_XMLPKGCONFIG
    fi

    if test -z "${LIBXML2_VERSION}"; then
        CHECK_XML2CONFIG([/usr/local/libxml2 /usr/local/xml2 /usr/local/xml /usr/local /opt/libxml2 /opt/libxml /opt/xml2 /opt/xml /opt /usr])
    fi
elif test "x${with_libxml}" != "xno"; then
    if test -n "${PKG_CONFIG}" && test -d "${with_libxml}"; then
        libxml2_multiarch=`${CC} ${CFLAGS} ${CPPFLAGS} -print-multiarch 2>/dev/null` || libxml2_multiarch=""
        for libxml2_pc_dir in "${with_libxml}/lib/${libxml2_multiarch:-.}/pkgconfig" \
            "${with_libxml}/lib/pkgconfig" "${with_libxml}/lib64/pkgconfig" \
            "${with_libxml}/share/pkgconfig"; do
            test -f "${libxml2_pc_dir}/${LIBXML2_PKG_NAME}.pc" || continue
            libxml2_pc_dir=`(cd "${libxml2_pc_dir}" && pwd -P)` || continue
            libxml2_pkg_config_path="${libxml2_pc_dir}${PKG_CONFIG_PATH:+:${PKG_CONFIG_PATH}}"

            dnl # Preserve search paths for dependencies, but require libxml2 from the requested prefix.
            libxml2_selected_pc_dir=`PKG_CONFIG_PATH="${libxml2_pkg_config_path}" ${PKG_CONFIG} --variable=pcfiledir "${LIBXML2_PKG_NAME}"`
            if test ! -d "${libxml2_selected_pc_dir}"; then
                dnl # pkgconf can return shell-escaped paths.
                libxml2_selected_pc_dir=$(printf '%s\n' "${libxml2_selected_pc_dir}" | sed 's/\\\(.\)/\1/g')
            fi
            if test -n "${libxml2_selected_pc_dir}" &&
                test "${libxml2_selected_pc_dir}/${LIBXML2_PKG_NAME}.pc" -ef "${libxml2_pc_dir}/${LIBXML2_PKG_NAME}.pc"; then
                CHECK_XMLPKGCONFIG
                if test -n "${LIBXML2_VERSION}"; then
                    break
                fi
            fi
        done
    fi

    if test -z "${LIBXML2_VERSION}"; then
        CHECK_XML2CONFIG(["${with_libxml}"])
    fi

    if test -z "${LIBXML2_VERSION}"; then
        AC_MSG_ERROR([libxml2 was not found at ${with_libxml} specified by --with-libxml])
    fi
fi

AC_SUBST(LIBXML2_CONFIG)
AC_SUBST(LIBXML2_VERSION)
AC_SUBST(LIBXML2_CFLAGS)
AC_SUBST(LIBXML2_CPPFLAGS)
AC_SUBST(LIBXML2_LDADD)
AC_SUBST(LIBXML2_LDFLAGS)

if test -z "${LIBXML2_VERSION}"; then
    AC_MSG_NOTICE([*** xml library not found.])
    ifelse([$2], , AC_MSG_ERROR([libxml2 is required]), $2)
else
    AC_MSG_NOTICE([using libxml2 v${LIBXML2_VERSION}])
    ifelse([$1], , , $1) 
fi
])
