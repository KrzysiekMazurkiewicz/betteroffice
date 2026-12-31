(
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
bun test --isolate packages/docx/src/yrs/projection.depth.test.ts packages/docx/src/yrs/projection.parity.test.ts packages/docx/src/yrs/sectionSavePlan.parity.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip)|^error'
exit ${PIPESTATUS[0]}
)
p=$?; echo "RESULT $p parity"
r=0
for c in "cargo clippy --locked -p betteroffice-docx --all-targets --all-features -- -D warnings" "cargo test --locked --no-fail-fast -p betteroffice-docx --all-features" "cargo check --locked -p betteroffice-docx --target wasm32-unknown-unknown --no-default-features --features fonts,fonts-latin,fonts-intl,fonts-cjk" "cargo check --locked -p betteroffice-docx --target wasm32-unknown-unknown --no-default-features" "cargo check --locked -p betteroffice-docx --target wasm32-unknown-unknown --no-default-features --features pdf"; do
  $c > n.log 2>&1; s=$?; [ $s = 0 ] || r=1
  grep -E '^error|^test result|FAILED|panicked|^  -->|^ +-->' n.log | head -60; [ $s = 0 ] || tail -40 n.log; echo "RESULT $s $c"
done
[ $p = 0 ] && [ $r = 0 ]
