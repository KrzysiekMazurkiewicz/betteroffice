t() { bun test $1 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail|skip)|Excess growth was [0-9]" | sort -u; }
sed -i 's/const SLACK_MIB = 14/const SLACK_MIB = -1000/' packages/docx/src/yrs/openHeapGrowth.test.ts
b() { bun run build:docx-wasm > /tmp/b.log 2>&1 || grep -E "^error" -A12 /tmp/b.log | head -40; }
cat >> crates/docx-parse/src/inline.rs <<'R'
#[test]
fn zz_size() { panic!("size {} form {}", std::mem::size_of::<RunContent>(), std::mem::size_of::<FieldFormData>()); }
R
cargo test --locked -p betteroffice-docx-parse --lib zz_size 2>&1 | grep -E "^size|^error" -A6
git checkout crates
b; echo "=== boxed"; t packages/docx/src/yrs/openHeapGrowth.test.ts; t packages/docx/src/yrs/fieldNeighbourSave.test.ts
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
git checkout 6d7e073f4a -- crates; b; echo "=== head"; t packages/docx/src/yrs/openHeapGrowth.test.ts
