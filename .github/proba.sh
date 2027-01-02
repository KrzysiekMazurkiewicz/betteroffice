export CARGO_TERM_COLOR=never
F=crates/docx-edit/src/ops/table/formatting.rs
t() { cargo test --locked -p betteroffice-docx-edit --test table_styles 2>&1 | grep -E "^error|FAILED|panicked|test result"; git checkout -q $F; }
echo "-- without the note"; perl -0pi -e 's/if !source\(&cell.tc_pr\) && !\(follows/if false \&\& !source(\&cell.tc_pr) \&\& !(follows/' $F; git diff --stat; t
echo "-- without the tie"; perl -0pi -e 's/\(properties\(&tbl_pr\)\?\.get\(CELLS\) == styles\.get\(CHANGE\)\)/(true || properties(\&tbl_pr)?.get(CELLS) == styles.get(CHANGE))/' $F; git diff --stat; t
echo "-- without before"; perl -0pi -e 's/if values\.get\(key\) != before/if false \&\& values.get(key) != before/' $F; git diff --stat; t
echo "-- without diagonals"; perl -0pi -e 's/clear_diagonals\(Arc::make_mut\(tc_pr\)\);//' $F; git diff --stat; t
exit 0
