unset CARGO_PROFILE_RELEASE_CODEGEN_UNITS
cargo fmt --all; git diff | base64 -w0 | sed 's/^/FMT /'; echo
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
r() { "$@" > /tmp/o.log 2>&1; echo "RC $? $*"; grep -aE "^test .*FAILED|^NATIVE|^test result: .* [1-9][0-9]* failed|^error|^warning: unused|panicked|^  *(left|right):|^  *-->" /tmp/o.log | cut -c1-700 | head -60; grep -a "^test result" /tmp/o.log | awk '{p+=$4;f+=$6} END{print "SUM",p,f}'; }
r cargo test --locked -p betteroffice-docx-edit --test table_minimal_patch -- --nocapture
r cargo test --locked -p betteroffice-docx-parse --lib
r cargo test --locked -p betteroffice-docx-edit --lib
bun run build:docx-wasm > /tmp/b.log 2>&1 || { echo BUILD FAILED; tail -20 /tmp/b.log; }
bun test --isolate packages/docx/src/yrs/tableRowSpans packages/agents/test/docx-merge-cells packages/docx/src/yrs/table 2>&1 | grep -aE "^\(fail|^ *[0-9]+ (pass|fail)|error:|Received|Expected" | cut -c1-900 | head -80
