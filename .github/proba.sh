export NODE_OPTIONS=--max-old-space-size=8192 CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > w.log 2>&1 || { tail -40 w.log; exit 1; }
r=0
run() { "$@"; s=$?; echo "RESULT $s $*" | cut -c1-200; [ $s = 0 ] || r=1; }
run git diff --exit-code -- packages/docx/src/wasm/generated
run bun scripts/check-changeset-length.ts
run bun run typecheck:shared
run bun run build:agents
run bun run --filter './packages/*' typecheck
run bun scripts/api-surface.ts --check docx
run bun test --isolate $(ls packages/docx/src/yrs/*.test.ts | grep -iE '/[^/]*(table|command|cell)[^/]*$')
run bun test --isolate packages/docx-react/src/components/DocxEditor/peerless packages/docx-react/src/commands
run bun test --isolate packages/docx-react/src/components/dialogs packages/docx-react/src/components/ui packages/docx-react/src/components/toolbar
run cargo fmt --all --check
run cargo clippy --locked -p betteroffice-docx-edit --all-targets -- -D warnings
run cargo test --locked -p betteroffice-docx-edit
exit $r
