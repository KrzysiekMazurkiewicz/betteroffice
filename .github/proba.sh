export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
OLD=90da972c778; OLD=$(git rev-parse $(git log --format=%h -1 --grep='keep ranges, style shading and more numbers')); echo "old $OLD"
Y=packages/docx/src/yrs; R=crates/docx-parse/src/row_ranges.rs
short() { grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip)|^error|^Expected|^Received|^Ran|SyntaxError' | sort -u; }
build() { bun run build:docx-wasm > build.log 2>&1; echo "build $1 $?"; grep -E '^error' -A8 build.log | head -40; }
speed() { cat >> $R <<'T'
#[cfg(test)]
mod speed {
    use super::*;
    #[test]
    fn large_table() {
        let n = 10_000u32;
        let xml = format!("<w:tbl>{}</w:tbl>{}", "<w:tr><w:tc><w:p></w:p></w:tc></w:tr>".repeat(n as usize), "<w:p></w:p>".repeat(n as usize));
        let rows: Vec<_> = (0..n).map(|row| BTreeSet::from([row])).collect();
        let at = std::time::Instant::now();
        assert!(rows_sharing_ranges(&xml, &rows).unwrap().is_empty());
        println!("SPEED {:?}", at.elapsed());
    }
}
T
cargo test --locked --release -p betteroffice-docx-parse --lib speed -- --nocapture 2>&1 | grep -E 'SPEED|^error' -A5; }
rust() { cargo test --locked -p betteroffice-docx-parse --lib row_ranges 2>&1 | grep -E '^test |test result|^error' -A3; }
echo "== with the change"; build new; bun test --isolate $Y/residentCommandTables.test.ts 2>&1 | short; rust
cp $R new.rs; speed; cp new.rs $R
echo "== without the change"
git checkout -q $OLD -- crates packages/docx/src/yrs/residentEngineSession.ts
build old; bun test --isolate $Y/residentCommandTables.test.ts 2>&1 | short
speed
echo "== old code, new unit tests"
python3 - <<'P'
import subprocess
old=subprocess.check_output(['git','show',':crates/docx-parse/src/row_ranges.rs'],text=True); new=open('new.rs').read()
open('crates/docx-parse/src/row_ranges.rs','w').write(old.split('#[cfg(test)]')[0]+'#[cfg(test)]'+new.split('#[cfg(test)]')[1])
P
rust
