export CARGO_PROFILE_DEV_DEBUG=0 CARGO_PROFILE_TEST_DEBUG=0
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
bun run build:agents > /dev/null 2>&1
bun test --isolate ./packages/docx/src/yrs/{struckEquationSave,wholeSaveUnread,trackedWordFieldSave,lastLineBreakSave,fieldsWhenAlone,trackedInlineContentSave,undeletableControls}.test.ts; echo "RESULT $? bun"
cargo test --locked --no-fail-fast -p betteroffice-docx-parse; echo "RESULT $? docx-parse"; cargo test --locked --no-fail-fast -p betteroffice-docx-edit --test session_save; echo "RESULT $? docx-edit"
