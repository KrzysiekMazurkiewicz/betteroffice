cargo fmt --all --check | head -40
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm >/tmp/b.log 2>&1; echo build $?; grep -E -A12 "^(error|warning)" /tmp/b.log | head -80
(cd packages/docx && bun x tsc --noEmit 2>&1 | head -20)
bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/residentCommands.test.ts 2>&1 | grep -vE "^\(pass\)" | tail -70
bun test --isolate packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts packages/docx-react/src/components/dialogs/TablePropertiesDialog.test.tsx 2>&1 | grep -vE "^\(pass\)" | tail -20
bun scripts/api-surface.ts --write docx 2>&1 | tail -3
echo PATCHBEGIN; git diff -- packages/docx/api packages/docx/src/wasm | gzip -9 | base64 -w 150; echo PATCHEND
CARGO_PROFILE_DEV_DEBUG=0 cargo test --locked -p betteroffice-docx-edit --lib ops::table 2>&1 | grep -vE "^test .* ok$|Compiling" | tail -40
CARGO_PROFILE_DEV_DEBUG=0 cargo test --locked -p betteroffice-docx-edit --test table_equal_rows 2>&1 | grep -vE "Compiling" | tail -40
