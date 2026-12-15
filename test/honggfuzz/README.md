# Honggfuzz transformation target

This optional ModSecurity v3 target tests `trim` and `removeNulls` in process.
Honggfuzz instruments the test program and those two transformation sources.
The target links the regular ModSecurity library for its other dependencies.

Build [Honggfuzz](https://github.com/google/honggfuzz) and add its `hfuzz_cc`
directory to `PATH`, or set `HONGGFUZZ_CXX` to the path to `hfuzz-clang++`.
Run the following commands from the source checkout.

```shell
./build.sh
./configure --enable-honggfuzz
make
```

To smoke-test the callback, pass a local fixture to the binary. This processes
the fixture once.

```shell
printf '%s\n' '  example  ' > honggfuzz-sample.txt
./test/honggfuzz/modsecurity_honggfuzz honggfuzz-sample.txt
```

The upstream [persistent fuzzing guide](https://github.com/google/honggfuzz/blob/master/docs/PersistentFuzzing.md)
describes running the Honggfuzz driver with targets that use
`LLVMFuzzerTestOneInput`.
