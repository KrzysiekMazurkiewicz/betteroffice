export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > wasm.log 2>&1 || { tail -40 wasm.log; exit 1; }
cd packages/docx
bun test src/yrs/trackedInlineContentSave.test.ts src/yrs/trackedNoteReferenceSave.test.ts src/yrs/rawInlines.test.ts src/yrs/openRouteParity.test.ts > ../../ts.log 2>&1
cd ../..
cargo test -p betteroffice-docx-edit --no-fail-fast --test projection_skeleton --test session_save --test structured_export_cases > rs.log 2>&1
grep -E '^(\s*)(Expected|Received|error:)|^\+|^-|^\(fail\)' ts.log | cut -c1-700 | head -700
echo "=== RUST"; grep -E '^error|panicked|FAILED|failed|test result|left:|right:' rs.log | cut -c1-900 | sort -u | head -80
echo "=== LIST"; grep -E '^\(fail\)' ts.log; tail -6 ts.log
