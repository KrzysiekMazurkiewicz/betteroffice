export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never
J=packages/docx/src/yrs; TS="$J/residentCommandTables.test.ts $J/trackedRowPairs.test.ts"; NEW=$(git rev-parse HEAD)
r() { bun run build:docx-wasm > /tmp/w.log 2>&1; echo "wasm $?"; for f in $TS; do echo "-- $f"; bun test --isolate $f 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)|^ROWPAIRS"; done; }
echo "=== FIX"; r
echo "=== FIRST COMMIT ONLY"; git checkout -q 05bc263457 -- crates packages; git checkout -q $NEW -- $TS; r
echo "=== PR HEAD"; git checkout -q 3d1aff3828 -- crates packages; git checkout -q $NEW -- $TS; r
