export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
D=packages/docx-react/src/components/dialogs/TablePropertiesDialog
P=crates/docx-parse/src/serializer/table.rs
f() { grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)$|^test .*(references|FAILED)|^test result|^error|error TS|Expected|Received|panicked'; }
rust() { cargo test --locked -p betteroffice-docx-parse --lib line_breaks_and_tabs 2>&1 | f; }
wasm() { bun run build:docx-wasm > w.log 2>&1; echo "wasm $?"; }
ts() { bun test --isolate $D.test.tsx 2>&1 | f; bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts 2>&1 | f; }
echo "== with the fix"; cargo fmt --all --check | head -20; wasm; rust; ts
(cd packages/docx && bun x tsc --noEmit | head -20); (cd packages/docx-react && bun x tsc --noEmit | head -20); echo tsc done
echo "== without the fix"
git checkout -q 7b4798b7f0 -- $D.tsx
sed -i 's/write_multiline_attr(&mut body, name, value);/empty_attr(\&mut body, name, "w:val", value);/' $P; grep -c 'empty_attr(&mut body, name, "w:val", value)' $P
wasm; rust; ts
