set -u
echo "RESULT == clippy facade"; cargo clippy --locked --all-targets -p betteroffice-docx -p betteroffice-agents -- -D warnings > /tmp/c 2>&1; echo "RESULT clippy $?"; tail -15 /tmp/c
for p in betteroffice-docx betteroffice-agents; do cargo test --locked --no-fail-fast -p $p > /tmp/t 2>&1; echo "RESULT $p exit $?"; grep -E '^test result|FAILED' /tmp/t | sort | awk '/^test result/{p+=$4;f+=$6;next}{print}END{print "RESULT passed",p,"failed",f}'; done
