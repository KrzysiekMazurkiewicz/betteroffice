export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
B=ae8afcfdd0; Y=packages/docx/src/yrs; P=packages/docx-react/src/components
f() { grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)|^error|Expected|Received|test result|FAILED|panicked|left:|right:' | cut -c1-260 | head -40; }
echo "== FMT"; cargo fmt --all --check | head -40
echo "== RUST WITH"; cargo test --locked -p betteroffice-docx-edit --test table_autofit_contents 2>&1 | f
bun run build:docx-wasm > wasm.log 2>&1; echo "wasm $?"; git status --short | head
T="$Y/residentCommandWorker.test.ts $Y/residentCommandTables.test.ts $P/DocxEditor/peerless/shellController.test.ts $P/toolbar/ToolbarOverflow.test.tsx"
echo "== TS WITH"; bun test --isolate $T 2>&1 | f
echo "== TSC"; (cd packages/docx && bun x tsc --noEmit | tail -5); (cd packages/docx-react && bun x tsc --noEmit | tail -5)
echo "== API"; bun scripts/api-surface.ts --check docx 2>&1 | tail -20
echo "== WITHOUT"
for x in $(git diff --name-only $B HEAD -- packages crates | grep -vE '\.test\.|/tests/'); do git checkout $B -- $x; done
bun test --isolate $T 2>&1 | f
cargo test --locked -p betteroffice-docx-edit --test table_autofit_contents 2>&1 | f
