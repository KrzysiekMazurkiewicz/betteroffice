export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
T="packages/docx/src/yrs/insertTable.test.ts packages/docx/src/docx/rezip/createEmpty.test.ts"
SRC="crates/docx-edit/src/ops/table.rs crates/docx-edit/src/seed.rs packages/docx/src/docx/rezip/createEmpty.ts"
show() { grep -E '^\((pass|fail)\)|^ *[0-9]+ (pass|fail|skip)|^error|Expected|Received|^Ran' | cut -c1-200 | head -60; }
FIX=$(git log --format=%H -1 --grep='keep the borders of a new table')
run() {
  echo "##### $1"
  bun run build:docx-wasm > build.log 2>&1 || { tail -30 build.log; return 1; }
  bun test --isolate $T 2>&1 | show
}
git checkout ba9704f6fa -- $SRC; run "PR head source with the new tests"
# The copy starts in a blank document, so also with only the engine at the PR head.
git checkout $FIX -- packages/docx/src/docx/rezip/createEmpty.ts
echo "##### PR head engine, new blank document"; bun test --isolate $T 2>&1 | show
git checkout $FIX -- $SRC; run "fixed"
bun test --isolate $T packages/docx/src/docx/emptyDocDefaults.test.ts packages/docx/src/docx/modelSave.test.ts packages/docx/src/yrs/tableClipboard.test.ts 2>&1 | show | tail -8
exit 0
