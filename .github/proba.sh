cargo fmt --all --check; echo "FMT $?"
t() { cargo test --locked -p betteroffice-docx-edit --lib widths 2>&1 | grep -E "^test |panicked|left:|right:|^error|test result" | cut -c1-240; }
echo NEW; t
cargo test --locked -p betteroffice-docx-edit --test table_equal_rows 2>&1 | grep "test result"
cargo clippy --locked --all-targets -p betteroffice-docx-edit -- -D warnings 2>&1 | grep -E "^error|Finished"
echo OLD
python3 - <<'P'
p="crates/docx-edit/src/ops/table.rs"; s=open(p).read()
a="""        if data.grid.len() < columns {
            ensure_grid(&mut data, columns);
        }
"""
assert s.count(a)==1
open(p,"w").write(s.replace(a,"        data.grid.resize(columns, Any::Number(0.0));\n"))
P
t
