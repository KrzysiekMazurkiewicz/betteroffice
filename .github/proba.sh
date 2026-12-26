set -u
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
Y=packages/docx/src/yrs
SRC="crates/docx-edit/src/ops/paragraph.rs crates/docx-edit/src/ops/resolve.rs packages/docx/src/yrs/yrsToDocument.ts"
t() { echo "=== $1"; shift; bun test --isolate "$@" 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)|^error|^[-+] ' | cut -c1-300 | head -${H:-90}; }
b() { bun run build:docx-wasm > build.log 2>&1; echo "build $?"; grep -E '^(error|warning)' -A9 build.log | head -60; }
echo "=== FMT"; cargo fmt --all; git diff -- crates | head -80
b; t FIX $Y/tabStopsSave.test.ts $Y/tabStopsInherited.test.ts
git checkout b248b1c0015fb13555e4e84a4db14f790baebdf1 -- $SRC; b
echo "=== WITHOUT"; bun test --isolate $Y/tabStopsSave.test.ts $Y/tabStopsInherited.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)' | sort -u
