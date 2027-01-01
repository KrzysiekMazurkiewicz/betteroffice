f=0
sed 's|<w:instrText> ADDIN|<w:instrText xml:space=\\"preserve\\"> ADDIN|' crates/docx-edit/tests/held_field_data.rs > /tmp/hfd_plain.rs
git fetch -q --depth 1 https://github.com/openooxml/betteroffice.git main && git worktree add -q /tmp/main FETCH_HEAD && (cd /tmp/main && git show HEAD:crates/docx-edit/tests/held_field_data.rs | sed 's|<w:instrText> ADDIN|<w:instrText xml:space=\\"preserve\\"> ADDIN|' > crates/docx-edit/tests/held_field_data.rs && git diff --stat && CARGO_TARGET_DIR=$OLDPWD/target cargo test --locked -p betteroffice-docx-edit --test held_field_data; echo "RESULT $? MAIN-WITH-PRESERVE")
cargo fmt --all --check || f=1
for p in betteroffice-docx-edit betteroffice-docx-parse betteroffice-docx; do cargo test --locked --no-fail-fast -p $p; s=$?; echo "RESULT $s $p"; [ $s = 0 ] || f=1; done
cp /tmp/hfd_plain.rs crates/docx-edit/tests/held_field_data.rs; cargo test --locked -p betteroffice-docx-edit --test held_field_data; echo "RESULT $? OURS-WITH-PRESERVE"
exit $f
