RT=table_styles
TESTS='packages/docx/src/yrs/tableStyles.test.ts packages/docx/src/yrs/inheritedFormattingSave.test.ts packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/residentToolbarMetadata.test.ts packages/docx/src/yrs/listDefinitionSave.test.ts packages/docx-react/src/components/toolbar packages/docx-react/src/components/ui packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts packages/docx-react/src/components/DocxEditor/yrsCommands.table.test.ts packages/docx-i18n'
r=0
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
echo "== check"; cargo check --locked -p betteroffice-docx-edit -p betteroffice-docx-parse -p betteroffice-docx-native --tests --message-format short 2>&1 | grep -E "^(crates|bindings|error|warning: unused)" | head -60; [ ${PIPESTATUS[0]} = 0 ] || { echo "CHECK FAILED"; exit 0; }
echo "== rust"; cargo test --locked -p betteroffice-docx-edit --lib -- ops::table 2>&1 | grep -vE '^test .* ok$|Compiling|Download' | tail -80
cargo test --locked -p betteroffice-docx-parse --lib -- styles 2>&1 | grep -vE '^test .* ok$|Compiling|Download' | tail -20; [ -n "$RT" ] && cargo test --locked -p betteroffice-docx-edit --test $RT 2>&1 | grep -vE '^test .* ok$|Compiling' | tail -80
echo "== wasm"; bun run build:docx-wasm --parity 2>&1 | grep -E "^error|warning: unused|Error" -A12 | head -60
git diff --stat -- packages/docx/src/wasm/generated
echo "== api"; bun scripts/api-surface.ts --write docx 2>&1 | tail -5; git diff -- packages/docx/api | head -150
echo "== tsc"; for p in docx docx-react; do (cd packages/$p && bun x tsc --noEmit 2>&1 | head -30); done
echo "== bun"; bun test --isolate $TESTS 2>&1 | grep -v '^(pass)' | head -250
bun scripts/check-changeset-length.ts
exit 0
