TESTS='packages/docx-i18n
packages/docx-react/src/commands
packages/docx-react/src/commands/commandGating.test.ts
packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts
packages/docx-react/src/components/toolbar
packages/docx-react/src/components/toolbar/ToolbarOverflow.test.tsx
packages/docx-react/src/components/toolbar/tableSplitMenu.test.tsx
packages/docx/src/docx/sessionRevisionIds.test.ts
packages/docx/src/yrs/blockBookmarksSave.test.ts
packages/docx/src/yrs/marksStandOnceSave.test.ts
packages/docx/src/yrs/mergedLowerCellsSave.test.ts
packages/docx/src/yrs/residentCommandTables.test.ts
packages/docx/src/yrs/sectionBreakMark.test.ts
packages/docx/src/yrs/tableSplit.test.ts
packages/docx/src/yrs/lockedContents.test.ts
packages/docx/src/docx/saveMessage.test.ts'
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never
WRITE_SAVE_MESSAGE=1 CARGO_TARGET_DIR=/tmp/tm cargo test --locked -p betteroffice-docx-parse --lib the_page_has_the_schema > /tmp/o-schema 2>&1; tail -4 /tmp/o-schema
( cargo fmt --all --check > /tmp/o-fmt 2>&1; cp /dev/null /tmp/o-rust
CARGO_TARGET_DIR=/tmp/tt cargo clippy --locked --all-targets -p betteroffice-docx-parse -p betteroffice-docx-edit --message-format short -- -D warnings 2>&1 | grep -E "error|warning: unused" | head -60 > /tmp/o-rust
CARGO_TARGET_DIR=/tmp/tt cargo test --locked -p betteroffice-docx-edit -p betteroffice-docx-parse -- table 2>&1 | grep -vE '^test .* ok$|Compiling|Download|running 0|0 passed|^$|Running' | tail -120 >> /tmp/o-rust ) &
( bun run build:docx-wasm --parity > /tmp/w.txt 2>&1; grep -E "^error|warning: unused|Error" -A12 /tmp/w.txt | head -60
(bun scripts/api-surface.ts --write docx 2>&1 | tail -5; git add -AN packages/docx/api packages/docx/src/wasm/generated; git diff --stat -- packages/docx/api packages/docx/src/wasm; echo APIPATCH; git diff -- packages/docx/api packages/docx/src/wasm packages/docx/src/docx/saveMessage.json crates/docx-parse/src/serializer/save_message | xz -9 | base64 -w 4000) > /tmp/o-api 2>&1
for p in docx docx-react; do (cd packages/$p && bun x tsc --noEmit 2>&1 | head -30) > /tmp/o-tsc-$p & done
bun test --isolate $TESTS 2>&1 | grep -vE '^\(pass\)|not wrapped in act|should be wrapped into act|^act\(\(\) =>|fire events that update|^\}\);$|assert on the output|This ensures that you|proposeChange is deprecated|DOCX_MINIMAL|endgroup|^$' > /tmp/o-bun; head -300 /tmp/o-bun; echo ...; grep '^(fail)' /tmp/o-bun | sort -u; tail -6 /tmp/o-bun
wait ) > /tmp/o-js 2>&1 &
wait
for f in fmt rust js api tsc-docx tsc-docx-react; do echo "== check $f"; cat /tmp/o-$f; done
(cd bindings/docx-native && cargo check --message-format short > /tmp/n.txt 2>&1 || { grep -E "error" /tmp/n.txt | head -40; echo "NATIVE CHECK FAILED"; })
bun scripts/check-changeset-length.ts
exit 0
