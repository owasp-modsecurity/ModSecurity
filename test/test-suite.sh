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

# Keep Automake logs in the build tree and resolve fixtures from the source tree.
runtime_dir="$test_dir/runtime"
[[ -d "$runtime_dir/test-cases" ]] || runtime_dir="$test_dir"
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
