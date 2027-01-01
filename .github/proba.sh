TESTS='packages/docx/src/yrs/residentCommandTextToTable.test.ts packages/docx/src/yrs/residentCommandTableToText.test.ts packages/docx/src/yrs/blockBookmarksSave.test.ts packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/listCommands.test.ts packages/docx-react/src/commands packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts packages/docx-react/src/components/DocxEditor/peerless/tableToTextDialog.test.tsx packages/docx-react/src/components/DocxEditor/peerless/toolbarInsert.test.ts packages/docx-i18n'
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never
( (cd bindings/docx-native && cargo check --message-format short > /tmp/n.txt 2>&1 || { grep -E "error" /tmp/n.txt | head -40; echo "NATIVE CHECK FAILED"; }) > /tmp/o-native 2>&1 ) &
( CARGO_TARGET_DIR=/tmp/tt cargo test --locked -p betteroffice-docx-edit --lib -- ops::table list_ ops::paragraph 2>&1 | grep -vE '^test .* ok$|Compiling|Download' | tail -120 > /tmp/o-rust ) &
( bun run build:docx-wasm --parity > /tmp/w.txt 2>&1; grep -E "^error|warning: unused|Error" -A12 /tmp/w.txt | head -60
git diff --stat -- packages/docx/src/wasm/generated
(bun scripts/api-surface.ts --write docx 2>&1 | tail -5; git diff -- packages/docx/api | head -150) > /tmp/o-api 2>&1
for p in docx docx-react; do (cd packages/$p && bun x tsc --noEmit 2>&1 | head -30) > /tmp/o-tsc-$p & done
bun test --isolate $TESTS 2>&1 | grep -v '^(pass)' | head -250
wait ) > /tmp/o-js 2>&1 &
wait
for f in native rust js api tsc-docx tsc-docx-react; do echo "== check $f"; cat /tmp/o-$f; done
bun scripts/check-changeset-length.ts
exit 0
