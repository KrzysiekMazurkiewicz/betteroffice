export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
r=0
s() { echo "== $*"; "$@" > step.log 2>&1; c=$?; grep -E '^\(fail\)|^error|Unhandled error|^ *[0-9]+ (pass|fail|skip)|^Expected' step.log | cut -c1-200 | head -40; echo "RESULT $c"; return $c; }
Y=packages/docx/src/yrs
s bun run build:docx-wasm || exit 1
s bun test --isolate $Y/groupBoxesSave.worker.test.ts $Y/logicalTableBorders.test.ts $Y/tableCommandOutsideSave.test.ts || r=1
s bun run --filter ./packages/docx typecheck || r=1
echo "#### main c73698e05a, a new row in place of the column in saveEdited: is the host's change saved?"
git checkout -q c73698e05a -- crates packages || exit 9
sed -i "/async function saveEdited/,/^}/s/session.insertColumn(CELL, 'right')/session.insertRow(CELL, 'below')/" $Y/groupBoxesSave.worker.test.ts
git diff -- $Y/groupBoxesSave.worker.test.ts | grep '^[-+] '
s bun run build:docx-wasm || exit 1
s bun test --isolate $Y/groupBoxesSave.worker.test.ts
exit $r
