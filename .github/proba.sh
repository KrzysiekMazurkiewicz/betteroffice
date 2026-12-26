cargo test --locked -p betteroffice-docx-edit --lib widths_for_the_first 2>&1 | grep -E "left|right|panicked|test result|error" 
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm >/dev/null 2>&1; echo build $?
bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts 2>&1 | grep -vE "^\(pass\)" | tail -70
