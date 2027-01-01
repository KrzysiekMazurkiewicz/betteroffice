export CARGO_PROFILE_DEV_DEBUG=0 CARGO_PROFILE_TEST_DEBUG=0
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
bun run build:agents > /dev/null 2>&1
bun test --isolate ./packages/docx/src/yrs/{passageSplitSave,projection.parity,rawInlines,trackedInlineContentSave,trackedNoteReferenceSave,unreadBesidePassageSave}.test.ts; echo "RESULT $? bun"
cargo test --locked --no-fail-fast -p betteroffice-docx --test edit_batches; echo "RESULT $? edit_batches"
cargo test --locked --no-fail-fast -p betteroffice-docx-edit --test projection_skeleton --test session_save --test structured_export_cases; echo "RESULT $? docx-edit"
