export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
SRC="crates/docx-edit/src/ops/table.rs crates/docx-edit/src/seed.rs"
FIX=$(git log --format=%H -1 --grep="style by position after row and column edits")
rust() { cargo test --locked -p betteroffice-docx-edit --test new_table_look 2>&1 | grep -E '^error|^test |^  left|^ right|edit [0-9]' | cut -c1-420; }
ts() {
  bun run build:docx-wasm > build.log 2>&1 || { tail -30 build.log; return 1; }
  bun test --isolate packages/docx/src/yrs/insertTable.test.ts packages/docx/src/docx/rezip/createEmpty.test.ts 2>&1 | grep -E '^\((pass|fail)\)|^ *[0-9]+ (pass|fail)|^error|^[-+] ' | cut -c1-200 | head -60
}
for r in 00d0e63faf ba9704f6fa f9d11b1b66 $FIX; do git checkout $r -- $SRC; echo "##### source $r"; rust; done
git checkout f9d11b1b66 -- $SRC; echo "##### TS source f9d11b1b66"; ts
git checkout $FIX -- $SRC; echo "##### TS fixed"; ts
exit 0
