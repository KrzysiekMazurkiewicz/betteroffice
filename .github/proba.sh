set -u
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
Y=packages/docx/src/yrs
SRC="crates/docx-edit/src/seed.rs crates/docx-edit/src/ops/paragraph.rs crates/docx-edit/src/ops/resolve.rs packages/docx/src/yrs/yrsToDocument.ts"
b() { bun run build:docx-wasm > build.log 2>&1; echo "build $?"; grep -E '^(error|warning: unused)|error\[' -A9 build.log | head -80; }
r() { bun test --isolate $Y/tabStopsSave.test.ts $Y/tabStopsInherited.test.ts > t.log 2>&1; }
s() { grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)' t.log | sed 's/ \[.*//' | sort -u; }
echo "=== FMT"; cargo fmt --all; git diff -- crates | head -150
b; r; echo "=== FIX"; s; grep -E '^\(fail\)|^error|^[-+] |tabStopsInherited.test.ts:[0-9]' t.log | cut -c1-200 | head -170
(cd packages/docx && bun x tsc --noEmit | grep -E 'yrsToDocument|tabStops' | head)
git checkout a05e8213f2b4400d02cf57565fd1ff9500588ff9 -- $SRC; b; r; echo "=== BEFORE"; s
git restore --source=93bd52f3b0 -- crates packages/docx/src; git restore --source=HEAD -- $Y/tabStopsInherited.test.ts; b; r; echo "=== MAIN"; s
