export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
run() { bun run build:docx-wasm > /tmp/b.log 2>&1 || tail -40 /tmp/b.log; bun test packages/docx/src/yrs/fieldNeighbourSave.test.ts -t "written from the model" 2>&1 | grep -vE "DOCX_MINIMAL|^\s*at |^[0-9 ]+\|" | tail -${2:-160}; echo "=== $1 done"; }
run head
git checkout 00d0e63faf -- crates packages/docx/src/yrs/yrsToDocument.ts packages/docx/src/yrs/documentToYrs.ts
run main 40
