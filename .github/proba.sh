export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
r=0
s() { echo "== $*"; "$@" > step.log 2>&1; c=$?; grep -E '^\(fail\)|^error|^ +--> |panicked|FAILED|failed$|test result|^ *[0-9]+ (pass|fail|skip)|Expected|Received|^warning: unused' step.log | grep -v 'test result: ok. 0 passed' | head -${L:-60}; echo "RESULT $c $*"; [ $c = 0 ] || { r=1; [ -n "$T" ] && tail -$T step.log; }; }
T=60 s cargo clippy --locked --all-targets -p betteroffice-docx-parse -p betteroffice-docx-edit -- -D warnings
s cargo test --locked --no-fail-fast -p betteroffice-docx-edit --test table_minimal_patch
s cargo test --locked --no-fail-fast -p betteroffice-docx-parse --lib serializer
T=30 s bun run build:docx-wasm
Y=packages/docx/src/yrs
L=120 s bun test --isolate $Y/tableCommandOutsideSave.test.ts $Y/mergedLowerCellsSave.test.ts $Y/tableMergeSave.test.ts $Y/tableRowSpansSave.test.ts $Y/tableBookmarksSave.test.ts $Y/spliceDifferential.test.ts $Y/tableBorders.test.ts
echo "#### without the fix"
git checkout -q 00b62a1ddf -- crates/docx-parse/src/serializer/table_splice.rs || exit 9
s bun run build:docx-wasm
s bun test --isolate $Y/mergedLowerCellsSave.test.ts $Y/tableCommandOutsideSave.test.ts
exit $r
