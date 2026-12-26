Y=packages/docx/src/yrs; R=crates/docx-parse/src/row_ranges.rs
cargo fmt --all --check; echo "fmt $?"
cargo clippy --locked --all-targets -p betteroffice-docx-parse -p betteroffice-docx-edit -- -D warnings > clippy.log 2>&1; echo "clippy $?"; grep -E '^(error|warning)' -A8 clippy.log | head -40
echo "== parse"; cargo test --locked -p betteroffice-docx-parse --lib row_ranges 2>&1 | grep -E '^test |^error' -A3
echo "== edit"; cargo test --locked -p betteroffice-docx-edit table 2>&1 | grep -E '^test result|FAILED|^error' | grep -v ' 0 passed; 0 failed'
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
bun run build:docx-wasm > build.log 2>&1; echo "build $?"
for t in residentCommandTables tableSort; do echo "== $t"; bun test --isolate $Y/$t.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip)|^error|^Ran'; done
speed() { cat >> $R <<'T'
#[cfg(test)]
mod speed {
    use super::*;
    #[test]
    fn overlapping() {
        let n = 10_000u32;
        let marks = |kind: &str| (0..n).map(|id| format!("<w:bookmark{kind} w:id=\"{id}\"/>")).collect::<String>();
        let row = |text: &str| format!("<w:tr><w:tc><w:p>{text}</w:p></w:tc></w:tr>");
        let xml = format!("<w:tbl>{}{}{}</w:tbl>", row(&marks("Start")), row("").repeat(n as usize - 2), row(&marks("End")));
        let rows: Vec<_> = (0..n).map(|row| BTreeSet::from([row])).collect();
        let at = std::time::Instant::now();
        assert_eq!(rows_sharing_ranges(&xml, &rows).unwrap().len(), n as usize);
        println!("SPEED {:?}", at.elapsed());
    }
}
T
cargo test --locked --release -p betteroffice-docx-parse --lib speed -- --nocapture 2>&1 | grep -E 'SPEED|^error' -A5; }
cp $R new.rs; echo "== speed new"; speed
echo "== speed old"; python3 - <<'P'
s=open('new.rs').read()
a=s.index("    spans.sort_unstable();"); b=s.index("    Some(shared)\n")
s=s[:a]+"    let mut shared = BTreeSet::new();\n    for (start, end) in spans {\n        shared.extend(start..=end);\n    }\n"+s[b:]
open('crates/docx-parse/src/row_ranges.rs','w').write(s)
P
cp $R old.rs; speed
cp old.rs $R; echo "== new test, old loop"; cargo test --locked -p betteroffice-docx-parse --lib row_ranges 2>&1 | grep -E '^test |^error' -A3
cp new.rs $R; echo "== new test, new loop"; cargo test --locked -p betteroffice-docx-parse --lib many_overlapping 2>&1 | grep -E '^test |^error' -A3
