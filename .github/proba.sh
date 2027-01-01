TESTS='packages/docx/src/yrs/tableSplit.test.ts packages/docx/src/yrs/inheritedFormattingSave.test.ts packages/docx/src/yrs/residentCommandTables.test.ts packages/docx-react/src/components/toolbar packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts packages/docx-i18n'
r=0
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
echo "== rust"; cargo test --locked -p betteroffice-docx-edit --lib -- ops::table 2>&1 | grep -vE '^test .* ok$|Compiling|Download' | tail -60
echo "== wasm"; bun run build:docx-wasm --parity 2>&1 | grep -E "^error|warning: unused|Error" -A12 | head -60
git diff --stat -- packages/docx/src/wasm/generated
echo "== api"; bun scripts/api-surface.ts --write docx 2>&1 | tail -5; git diff -- packages/docx/api | head -150
echo "== tsc"; for p in docx docx-react; do (cd packages/$p && bun x tsc --noEmit 2>&1 | head -30); done
echo "== bun"; bun test --isolate $TESTS 2>&1 | grep -v '^(pass)' | head -250
bun scripts/check-changeset-length.ts
exit 0
