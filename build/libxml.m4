dnl Check for LIBXML2 Libraries
dnl Sets:
dnl  LIBXML2_CFLAGS
dnl  LIBXML2_LDADD
dnl  LIBXML2_LDFLAGS
dnl  LIBXML2_VERSION
dnl  LIBXML2_DISPLAY
dnl  LIBXML2_FOUND

AC_DEFUN([CHECK_LIBXML2], [
AC_REQUIRE([AC_PROG_AWK])
MSC_CHECK_LIB([LIBXML2], [libxml-2.0], [libxml/parser.h], [xml2],
    [-DWITH_LIBXML2], [2.6.29], [libxml], [libxml2], [strict])
]) # AC_DEFUN [CHECK_LIBXML2]

dnl _MSC_TRY_XML2_CONFIG(SCRIPT, MIN_VERSION)
AC_DEFUN([_MSC_TRY_XML2_CONFIG], [
_msc_xml_config="$1"
case "${_msc_xml_config}" in
    */*) ;;
    *) _msc_xml_config="./${_msc_xml_config}" ;;
esac

if _msc_xml_version="$("${_msc_xml_config}" --version)" &&
    test -n "${_msc_xml_version}"; then
    AS_VERSION_COMPARE([${_msc_xml_version}], [$2], [_msc_xml_version=""])
    if test -n "${_msc_xml_version}" &&
        _msc_xml_cflags="$("${_msc_xml_config}" --cflags)" &&
        _msc_xml_libs="$("${_msc_xml_config}" --libs)" &&
        test -n "${_msc_xml_libs}"; then
        LIBXML2_CFLAGS="${_msc_xml_cflags}"
        LIBXML2_LDADD="${_msc_xml_libs}"
        LIBXML2_VERSION="${_msc_xml_version}"
    fi
fi
]) # _MSC_TRY_XML2_CONFIG

dnl _MSC_CHECK_XML2_HEADER_VERSION(INCLUDE_DIR, MIN_VERSION)
AC_DEFUN([_MSC_CHECK_XML2_HEADER_VERSION], [
_msc_check_version=""
if test -r "$1/libxml/xmlversion.h"; then
    _msc_check_version="$(${AWK} '
        $[]2 == "LIBXML_DOTTED_VERSION" && $[]1 == "#define" {
            gsub(/"/, "", $[]3)
            print $[]3
            exit
        }' "$1/libxml/xmlversion.h")"
    AS_VERSION_COMPARE([${_msc_check_version}], [$2], [_msc_check_version=""])
fi
]) # _MSC_CHECK_XML2_HEADER_VERSION
