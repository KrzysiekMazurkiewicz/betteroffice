export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm || exit 1
bun test --isolate packages/docx/src/yrs/tabStopsInherited.test.ts packages/docx/src/yrs/decidedLineSave.test.ts packages/docx/src/yrs/trackedBreakSave.test.ts packages/docx/src/yrs/trackedInlineContentSave.test.ts 2>&1 | tee t.log
grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip|todo)' t.log
bunx tsc --noEmit -p packages/docx 2>&1 | grep -E "tabStopsInherited" | head
cargo test --locked -p betteroffice-docx-edit --lib ops:: 2>&1 | tail -15
