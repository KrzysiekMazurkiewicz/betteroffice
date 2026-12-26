export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
t() { bun test $1 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail|skip)|Excess growth" | sort -u; }
go() { echo "=== $1"; bun run build:docx-wasm > /tmp/b.log 2>&1 || grep -E "^error" -A12 /tmp/b.log | head -40; t packages/docx/src/yrs/fieldNeighbourSave.test.ts; t packages/docx/src/yrs/openHeapGrowth.test.ts; }
go fix
git checkout 6d7e073f4a -- crates packages/docx/src/yrs/yrsToDocument.ts packages/docx/src/types
go head
git checkout 00d0e63faf -- crates packages/docx/src/yrs/yrsToDocument.ts
go main
