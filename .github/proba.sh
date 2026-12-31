r=0
step() { echo "::group::$*"; "$@"; local s=$?; echo "::endgroup::"; echo "RESULT $s $*"; [ $s = 0 ] || r=1; }
engine() { CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity; }
types() { bun run --filter './packages/*' typecheck; }
step cargo fmt --all --check
step engine; [ $r = 0 ] || exit 1
step git diff --exit-code -- packages/docx/src/wasm/generated
step bun scripts/check-changeset-length.ts
step bun run typecheck:shared
step bun run build:agents
step types
step bun scripts/api-surface.ts --check docx
step bun test --isolate $(ls packages/docx/src/yrs/*.test.ts | grep -iE 'table|command|cell|sectionSavePlan.parity') packages/docx-react/src/components/DocxEditor/peerless packages/docx-react/src/components/DocxEditor/yrsCommands.table.test.ts packages/docx-react/src/components/DocxEditor/hooks/useDocxCommands.test.tsx packages/docx-react/src/components/dialogs packages/docx-react/src/components/toolbar packages/docx-react/src/commands packages/docx-i18n
step cargo clippy --locked --all-targets -p betteroffice-docx-parse -p betteroffice-docx-layout -p betteroffice-docx-edit -- -D warnings
step cargo test --locked --no-fail-fast -p betteroffice-docx-parse -p betteroffice-docx-layout -p betteroffice-docx-edit
exit $r
