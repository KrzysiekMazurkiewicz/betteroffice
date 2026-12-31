r=0
step() { echo "=== $(date +%T) $*"; "$@"; s=$?; echo "RESULT $s $*"; [ $s = 0 ] || r=1; }
step cargo fmt --all --check
step cargo clippy --locked --all-targets -p betteroffice-docx-edit -- -D warnings
step cargo test --locked --no-fail-fast -p betteroffice-docx-edit --test table_minimal_patch --test paragraph_patch_plan --test paragraph_identities
step cargo test --locked --no-fail-fast -p betteroffice-docx --all-features
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
step bun run build:docx-wasm
step bun run build:xlsx-wasm
step bun run build:pptx-wasm
step bun run build:agents
step bun test --isolate packages/agents/test/mcp.test.ts packages/agents/test/docx-mcp.test.ts
exit $r
