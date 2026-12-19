# Runs each case of one regression test file in its own process, as
# test/test-suite.sh does for the autotools build: collections stored with
# LMDB stay open for the life of the process, so cases run in one process
# would see each other's data.
#
# cmake -DRUNNER=<regression_tests> -DTEST_FILE=<file> -P run-regression-test.cmake

execute_process(COMMAND ${RUNNER} countall ${TEST_FILE}
  OUTPUT_VARIABLE count
  OUTPUT_STRIP_TRAILING_WHITESPACE
  RESULT_VARIABLE rc)
# Unlike test/test-suite.sh, which reports such a file as SKIP, a failing
# countall fails the test: YAJL is a mandatory dependency of the Windows
# build, so it means regression_tests crashed or could not read or parse the
# file, and a SKIP would hide that.
if(NOT rc EQUAL 0 OR NOT count MATCHES "^[0-9]+$")
  message(FATAL_ERROR "${RUNNER} countall ${TEST_FILE} failed (${rc}): ${count}")
endif()

set(failed 0)
if(count GREATER 0)
  foreach(i RANGE 1 ${count})
    execute_process(COMMAND ${RUNNER} ${TEST_FILE}:${i} RESULT_VARIABLE rc)
    if(NOT rc EQUAL 0)
      math(EXPR failed "${failed} + 1")
    endif()
  endforeach()
endif()

if(failed GREATER 0)
  message(FATAL_ERROR "${failed} of ${count} cases failed in ${TEST_FILE}")
endif()
