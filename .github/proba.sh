set -o pipefail
cargo fmt --all --check >/dev/null 2>&1 && echo "FMT ok" || { echo FMT; cargo fmt --all; git diff -- crates; }
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm >/tmp/b.log 2>&1 || tail -40 /tmp/b.log
git diff --stat -- packages/docx/src/wasm/generated
for p in docx docx-react; do (cd packages/$p && bun x tsc --noEmit && echo "TSC $p ok" || echo "TSC $p FAIL"); done 2>&1 | head -40
t() { bun test --isolate "$@" 2>&1 | grep -v '^(pass)' | tail -150; }
t packages/docx/src/yrs/tableFormula.test.ts packages/docx/src/yrs/tableNumber.test.ts
t packages/docx/src/yrs/residentCommandTableFormulas.test.ts
t packages/docx-react/src/components/DocxEditor/peerless/tableFormulaDialog.test.tsx packages/docx-react/src/components/toolbar/tableFormulaMenu.test.tsx packages/docx-react/src/commands packages/docx-i18n
bun scripts/check-changeset-length.ts && echo CHANGESET ok
bun scripts/api-surface.ts --write docx >/dev/null 2>&1; git add -A packages/docx/api; echo APIDIFF; git diff --cached -- packages/docx/api | head -200; echo APIEND
true
