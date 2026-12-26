set -u
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
Y=packages/docx/src/yrs
SRC="crates/docx-parse/src/tabs.rs crates/docx-parse/src/formatting.rs crates/docx-edit/src/seed.rs crates/docx-edit/src/ops/paragraph.rs crates/docx-edit/src/ops/resolve.rs packages/docx/src/utils/paragraphFormattingMerge.ts packages/docx/src/yrs/documentToYrs.ts packages/docx/src/yrs/yrsToDocument.ts"
t() { echo "=== $1"; shift; bun test --isolate "$@" 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)' | cut -c1-200; }
b() { bun run build:docx-wasm > build.log 2>&1; echo "build $?"; }
F="$Y/tabStopsSave.test.ts $Y/tabStopsInherited.test.ts"
b; t FIX $F
git checkout e681a599ade7fdaccbb2ad0b68545241406b2594 -- $SRC; b; t MERGE-WITHOUT-FIX $F
git checkout 93bd52f3b01ec65b53c4a8af0cb2851b925aadfa -- $SRC; b; t MAIN $F
