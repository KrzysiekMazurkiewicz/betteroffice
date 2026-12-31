export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never NODE_OPTIONS=--max-old-space-size=8192
set -x
cargo test -p betteroffice-docx-edit --lib ops::table 2>&1 | grep -E "^error|FAILED|failed|panicked|test result"; echo "RESULT rust done"
bun run build:docx-wasm > w.log 2>&1 || tail -40 w.log
(cd bindings/docx-native && bunx napi build --platform --release -- --locked && bun run --if-present build:js) > n.log 2>&1 || tail -30 n.log
git diff --exit-code -- 'bindings/*-native/index.d.ts'; echo "RESULT declarations $?"
bun test bindings/engine-parity/docx.test.ts bindings/docx-native/index.test.ts 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)"; bun test bindings/engine-parity/docx.test.ts 2>&1 | grep -E "reorder_rows|table_has_header|table_rows_sharing"; echo "RESULT native done"
sed -i 's/ && !continues_merge(cell))/ \&\& (true || !continues_merge(cell)))/' crates/docx-edit/src/ops/table.rs; git diff --stat -- crates
cargo test -p betteroffice-docx-edit --lib ops::table 2>&1 | grep -E "^error|FAILED|failed|panicked|test result"; echo "RESULT rust without fix done"
