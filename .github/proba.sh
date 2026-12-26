OLD=c7966bf4063d43e821b1fd661cd4471ec3e1a6d0
sum() { awk '/^test result/ {p+=$4; f+=$6; i+=$8} END {print "total",p+0,f+0,i+0}' $1; grep -E "FAILED|panicked|^error|left:|right:" $1 | cut -c1-200 | sort -u | head -20; }
echo "== START"
cargo fmt --all --check > fmt.log; echo "RESULT $? fmt"; head -40 fmt.log
cargo clippy --locked --all-targets -p betteroffice-docx -- -D warnings > c.log 2>&1; echo "RESULT $? clippy"; grep -A8 "^error" c.log | head -30
cargo test --locked --no-fail-fast -p betteroffice-docx > d.log 2>&1; echo "RESULT $? betteroffice-docx"; sum d.log
cargo test --locked --no-fail-fast -p betteroffice-docx --features raster,fonts-latin --test localized_normal > l.log 2>&1; echo "RESULT $? localized_normal"; grep "^test " l.log
A=$(cargo metadata --no-deps --format-version 1 | grep -o '"name":"betteroffice-agents[a-z-]*"' | head -1 | cut -d'"' -f4); echo "agents crate $A"
cargo test --locked --no-fail-fast -p $A > a.log 2>&1; echo "RESULT $? $A"; sum a.log
echo "== red: before this commit"; git checkout -q $OLD -- crates/betteroffice-docx/src
cargo test --locked --no-fail-fast -p betteroffice-docx --features raster,fonts-latin --test localized_normal > r.log 2>&1; echo "RESULT $? red"; grep "^test " r.log; grep -E "panicked|left:|right:" r.log | cut -c1-200
git checkout -q HEAD -- crates/betteroffice-docx
echo "== END"
