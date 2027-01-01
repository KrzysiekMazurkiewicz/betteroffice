set -o pipefail; f=0
run() { echo "::group::$1"; shift; "$@"; local s=$?; echo "::endgroup::"; echo "RESULT $s $*"; [ $s = 0 ] || f=1; }
run fmt cargo fmt --all --check
run edit cargo test --locked --no-fail-fast -p betteroffice-docx-edit
sed -i '/pub fn reorder_rows(/,/let mut data/s/self\.table_to_change(&txn, locator)/table_at(\&txn, locator)/' crates/docx-edit/src/ops/table.rs; git diff --stat
echo "WITHOUT THE FIX (must fail):"; cargo test --locked -p betteroffice-docx-edit --lib every_table_command_refuses; echo "RESULT-WITHOUT $?"; git checkout crates
run clippy cargo clippy --locked -p betteroffice-docx-edit --all-targets -- -D warnings
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm > build.log 2>&1 || { tail -40 build.log; exit 1; }
run tables bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/tableSort.test.ts packages/docx/src/yrs/tableCommands.test.ts packages/docx/src/yrs/residentCommandWorker.test.ts
run react bun test --isolate packages/docx-react/src/components/DocxEditor/peerless packages/docx-react/src/components/toolbar packages/docx-react/src/commands packages/docx-react/src/components/DocxEditor/cellSelectionFormatting.test.tsx
exit $f
