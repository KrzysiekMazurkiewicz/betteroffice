export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
cargo clippy --locked --all-targets -p betteroffice-docx-parse -p betteroffice-docx-edit -- -D warnings > clippy.log 2>&1 || { grep -E -A14 '^(error|warning)' clippy.log | head -200; }
bun run build:docx-wasm > wasm.log 2>&1 || { grep -A14 '^error' wasm.log | head -200; tail -20 wasm.log; exit 1; }
bun run typecheck:shared > tc.log 2>&1; (cd packages/docx && bunx tsc --noEmit) >> tc.log 2>&1; echo "=== TYPES"; grep -E 'error' tc.log | head -40
bun test --isolate packages/docx/src/yrs > ts.log 2>&1
grep -vE '^\(pass\)' ts.log | cut -c1-500 | head -1200
echo "=== LIST"; grep -E '^\(fail\)' ts.log | sort -u; tail -6 ts.log
cargo test --locked --no-fail-fast -p betteroffice-docx-parse -p betteroffice-docx-edit > rust.log 2>&1
echo "=== RUST"; grep -E '^test .*FAILED|panicked at' -A6 rust.log | head -200; grep -E '^test result' rust.log | grep -v ' 0 failed'; echo "=== END"
