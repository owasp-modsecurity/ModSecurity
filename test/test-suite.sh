#!/usr/bin/env bash

test_dir="$PWD/test"
param_count=$(($# - 1))
params=("${@:1:$param_count}")
file=${@: -1}
[[ "$file" == /* ]] || file="$PWD/$file"

run_case() {
    local output status
    output=$($VALGRIND "${params[@]}" "$@" 2>&1)
    status=$?
    if [[ -n "$output" ]]; then
        printf '%s\n' "$output"
    fi
    if (( status != 0 )) && ! grep -q '^:test-result: FAIL' <<< "$output"; then
        printf ':test-result: FAIL test runner exited with status %d: %s\n' "$status" "${!#}"
    fi
}

if [[ "$file" == *"test-cases/regression/"* ]]; then
    runner="$test_dir/regression_tests"
else
    runner="$test_dir/unit_tests"
fi

if [[ ! -x "$runner" ]]; then
    printf ':test-result: SKIP: test program unavailable: %s\n' "$file"
    exit 0
fi

if [[ ! -f "$file" ]]; then
    printf ':test-result: FAIL test input not found: %s\n' "$file"
    exit 1
fi

if ! source_test_dir=$(cd -- "$(dirname -- "$0")" && pwd -P); then
    printf ':test-result: FAIL could not locate source test directory\n'
    exit 1
fi

runtime_dir="$test_dir"
if [[ ! "$test_dir" -ef "$source_test_dir" ]]; then
    # Keep writable test files in the build tree and share the source fixtures.
    if ! runtime_dir=$(mktemp -d "$test_dir/runtime.XXXXXXXX"); then
        printf ':test-result: FAIL could not create test runtime directory\n'
        exit 1
    fi
    trap 'rm -rf -- "$runtime_dir"' EXIT
    if ! ln -s "$source_test_dir/test-cases" "$runtime_dir/test-cases"; then
        printf ':test-result: FAIL could not link the test fixtures\n'
        exit 1
    fi
fi
if ! cd "$runtime_dir"; then
    printf ':test-result: FAIL could not enter test directory: %s\n' "$runtime_dir"
    exit 1
fi

if [[ "$runner" == "$test_dir/regression_tests" ]]; then
    if ! amount=$("$runner" countall "$file"); then
        printf ':test-result: FAIL could not count regression cases: %s\n' "$file"
        exit 1
    fi

    for i in $(seq 1 "$amount"); do
        run_case "$runner" "$file:$i"
        echo $VALGRIND "${params[@]}" "$runner" "$file:$i"
    done
else
    run_case "$runner" "$file"
fi
