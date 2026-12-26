export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > /tmp/b.log 2>&1 || grep -E "^error" -A12 /tmp/b.log | head -60
bun test packages/docx/src/yrs/fieldNeighbourSave.test.ts 2>&1 | grep -vE "DOCX_MINIMAL|^\s*at |^[0-9 ]+\||^\(pass" | cut -c1-400 | tail -90
bun test --isolate packages/docx/src/yrs 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail|skip)" | sort -u | head -40
bun scripts/api-surface.ts --check docx 2>&1 | tail -15
(cd packages/docx && bun x tsc --noEmit | head)
cargo test --locked -p betteroffice-docx-parse 2>&1 | grep -E "FAILED|panicked|^error" -A6 | head -40
