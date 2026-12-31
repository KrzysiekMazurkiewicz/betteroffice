export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
set -x
bun scripts/check-engine-surface.ts docx; echo "RESULT surface $?"
cargo test -p docx-edit --lib ops::table 2>&1 | grep -E "^error|-->|FAILED|failed|panicked|test result"
bun run build:docx-wasm > w.log 2>&1 || tail -40 w.log
echo "RESULT generated:"; git status --short | head
T="packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/residentTableUnavailable.worker.test.ts"
bun test $T 2>&1 | grep -vE "^\(pass\)" | tail -80; echo "RESULT merged ts done"
(cd bindings/docx-native && bunx napi build --platform --release -- --locked && bun run --if-present build:js) > n.log 2>&1 || tail -60 n.log
git diff --exit-code -- 'bindings/*-native/index.d.ts'; echo "RESULT declarations $?"
bun test bindings/engine-parity/docx.test.ts bindings/docx-native/index.test.ts 2>&1 | grep -vE "^\(pass\)" | tail -60; echo "RESULT parity done"
# the same tests without the two fixes
python3 - <<'P'
p='crates/docx-edit/src/ops/table.rs'; s=open(p).read()
a=' && !continues_merge(cell)'; assert s.count(a)==1; s=s.replace(a,' && (true || !continues_merge(cell))')
a='get_mut("_originalFormatting") {\n            let original = Arc::make_mut(original);\n            if let Some(Any::Map(sides))'
assert s.count(a)==1; s=s.replace(a,a.replace('"_originalFormatting"','"_none"')); open(p,'w').write(s)
p='packages/docx/src/yrs/residentCommandTables.ts'; s=open(p).read()
a=' || row.cells.some(continuesMerge)'; assert s.count(a)==1; s=s.replace(a,''); open(p,'w').write(s)
P
cargo test -p docx-edit --lib ops::table 2>&1 | grep -E "^error|FAILED|failed|panicked|test result"
bun run build:docx-wasm > w.log 2>&1 || tail -40 w.log
bun test packages/docx/src/yrs/residentCommandTables.test.ts 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)"; echo "RESULT without fixes done"
