export CARGO_TERM_COLOR=never NODE_OPTIONS=--max-old-space-size=8192
set -f
r() { "$@" > step.log 2>&1; local s=$?; echo "RESULT $s $*"; [ $s = 0 ] || grep -aE "^error|error TS|\(fail\)|panicked|^\+|^-" step.log | head -30; }
df -h / | tail -1
r bun run build:docx-wasm --parity
r git diff --exit-code -- packages/docx/src/wasm/generated
r bun scripts/check-changeset-length.ts
r bun scripts/check-engine-surface.ts docx
r bun run typecheck:shared
r bun run build:agents
r bun run --filter './packages/*' typecheck
r bun scripts/api-surface.ts --check docx
T=$(find packages/docx/src/yrs -maxdepth 1 -name '*.test.ts*' | grep -iE 'table|command|cell|merge|row|column' | sort | sed 's|^|./|')
bun test --isolate $T ./packages/docx-react/src/components/DocxEditor/peerless ./packages/docx-react/src/commands > t.log 2>&1; echo "RESULT $? tests: $(echo "$T" | wc -l) files of docx, plus peerless and commands"
grep -aE "^\(fail\)|^ *[0-9]+ (pass|fail|skip)|^Ran" t.log | sort -u | head -40
r cargo fmt --all --check
r cargo clippy --locked --all-targets -p betteroffice-docx-edit -- -D warnings
cargo test --locked --no-fail-fast -p betteroffice-docx-edit > c.log 2>&1; echo "RESULT $? cargo test docx-edit"
grep -aE "FAILED|^error" c.log | head -20; awk '/^test result/{p+=$4;f+=$6} END{print "rust pass",p,"fail",f}' c.log
df -h / | tail -1
