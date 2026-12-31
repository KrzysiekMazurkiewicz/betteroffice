export NODE_OPTIONS=--max-old-space-size=8192 CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > w.log 2>&1 || { tail -40 w.log; exit 1; }
r=0; set -f
for c in "bun scripts/check-changeset-length.ts" "bun run typecheck:shared" "bun run build:agents" "bun run --filter ./packages/* typecheck" "bun scripts/api-surface.ts --check docx" "git diff --exit-code -- packages/docx/src/wasm/generated" "bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts"; do $c; s=$?; echo "RESULT $s $c"; [ $s = 0 ] || r=1; done
exit $r
