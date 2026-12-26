unset CARGO_PROFILE_RELEASE_CODEGEN_UNITS
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
r() { "$@" > /tmp/o.log 2>&1; echo "RC $? $*"; grep -aE "^test .*FAILED|^error|panicked" /tmp/o.log | cut -c1-300 | head -40; grep -a "^test result" /tmp/o.log | awk '{p+=$4;f+=$6} END{print "SUM",p,f}'; }
go() { echo "== $1"
r cargo test --locked --no-fail-fast -p betteroffice-docx-edit --test table_minimal_patch
r cargo test --locked --no-fail-fast -p betteroffice-docx-parse --lib serializer
r cargo test --locked --no-fail-fast -p betteroffice-docx-edit --lib seed::
bun run build:docx-wasm > /tmp/b.log 2>&1 || { echo BUILD FAILED; tail -20 /tmp/b.log; }
bun test --isolate packages/docx/src/yrs/tableRowSpans 2>&1 | grep -aE "^\(fail|^ *[0-9]+ (pass|fail)"; }
go WITH
# old sources, new tests: Rust unit tests live beside the code, so only the non-test part of each file goes back
python3 - <<'P'
import subprocess
def old(f): return subprocess.check_output(['git','show','24b2615a2f:'+f],text=True)
for f in ['crates/docx-edit/src/ops/table.rs','crates/docx-edit/src/identity.rs','crates/docx-parse/src/serializer/table.rs','packages/docx/src/yrs/tableRowSpans.ts']: open(f,'w').write(old(f))
f='crates/docx-edit/src/seed.rs';m='#[cfg(test)]\nmod tests {';n=open(f).read();o=old(f)
assert n.count(m)==1==o.count(m);open(f,'w').write(o[:o.index(m)]+n[n.index(m):])
P
git diff --stat HEAD
go WITHOUT
