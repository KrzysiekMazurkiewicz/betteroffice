#!/bin/bash
# Focused table tests, then the same with the refusals of the planner and the splicer printed.
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
T="cargo test --locked -p betteroffice-docx-edit --test table_minimal_patch"
$T > rust.log 2>&1; echo "== rust"; grep -E "^test result|FAILED$|^error" -A5 rust.log | cut -c1-300 | head -40
bun run build:docx-wasm > wasm.log 2>&1; echo "== engine $?"; grep -E "^error" -A6 wasm.log | head -20
for t in tableCommandOutsideSave tableMergeSave tableBookmarksSave spliceDifferential; do
  bun test packages/docx/src/yrs/$t.test.ts > ts.log 2>&1
  echo "== $t"; grep -E "^ *[0-9]+ (pass|fail)|^\(fail|^ +\"trial" ts.log | sort -u | cut -c1-300
done
cat > trace.py <<'PY'
# In the shared work folder only: prints the line of every None that leaves the planner or the splicer.
import re
def fn(s,name):
    a=re.search(r'(?m)^(pub(\(\w+\))? )?fn '+name+r'\b',s).start(); return a,s.index('\n}\n',a)
def instrument(p,names):
    s=open(p).read()
    spans=sorted((fn(s,n) for n in names),reverse=True) if names else [(0,len(s))]
    for a,b in spans:
        base=s[:a].count('\n')+1; out=[]
        for i,l in enumerate(s[a:b].split('\n')):
            tag='eprintln!("NONE %s:%d")'%(p.split('/')[-1],base+i)
            l=l.replace('return None','{ %s; return None }'%tag) if '=> return None' not in l else l.replace('=> return None','=> { %s; return None }'%tag)
            l=re.sub(r'\)\?;$',lambda m:').or_else(|| { %s; None })?;'%tag,l)
            out.append(l)
        s=s[:a]+'\n'.join(out)+s[b:]
    open(p,'w').write(s)
instrument('crates/docx-edit/src/identity.rs',['spliced_part_with','admit_table_rewrites'])
instrument('crates/docx-parse/src/serializer/splice.rs',['splice_story_part_inner'])
instrument('crates/docx-parse/src/serializer/table_splice.rs',['patch_tables','located','metadata_edits'])
p='crates/docx-parse/src/serializer/table_splice.rs'; s=open(p).read()
s=s.replace('''        let mut output = if same_row {''','''        eprintln!("ROW NONE same_row {same_row} same_cells {same_cells} BEFORE {before} AFTER {after}");
        let mut output = if same_row {''',1)
open(p,'w').write(s)
PY
python3 trace.py || exit 1
for t in $(grep -E "FAILED$" rust.log | awk '{print $2}'); do echo "#### $t"; $T -- --nocapture --test-threads=1 --exact $t 2>&1 | grep -E "NONE|^error|panicked" -A1 | cut -c1-2500; done
exit 0
