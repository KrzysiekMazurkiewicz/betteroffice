export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > wasm.log 2>&1 || { tail -40 wasm.log; exit 1; }
cd packages/docx
bun test src/yrs/trackedInlineContentSave.test.ts > ../../ts.log 2>&1
cd ../..
grep -vE '^\(pass\)' ts.log | cut -c1-600 | head -1800
echo "=== LIST"; grep -E '^\(fail\)' ts.log | sort -u; tail -6 ts.log
