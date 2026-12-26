export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
OLD=adf63bdf94
J=packages/docx/src/yrs; K=packages/docx-react/src/components/DocxEditor; F=crates/docx-edit/src/ops/table.rs
t() { for f in $J/residentCommandTables.test.ts $J/trackedRowPairSaves.test.ts $K/inThreadTableSuggestions.test.tsx; do echo "-- $f"; bun test --isolate $f 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)|^Expected|^Received|test\.tsx?:[0-9]+:" | awk '!s[$0]++' | head -30; done; }
rs() { cargo test --locked -p betteroffice-docx-edit --lib -- suggested_table_deletion 2>&1 | grep -E "^test |panicked|^error"; }
w() { bun run build:docx-wasm > /tmp/w.log 2>&1; echo "wasm $?"; }
echo "=== FIX"; cargo fmt --all --check; echo "fmt $?"; rs; w; bun scripts/api-surface.ts --check docx 2>&1 | tail -3; t
cat > $J/zz.test.ts <<'T'
import { expect, test } from 'bun:test';
import { TIMEOUT, openCommandEngine } from './residentCommandTestSupport';
import { mergeMixesRowSuggestions, type TablePayload } from './storyPlainText';
test('ids', async () => {
  const mark = (id: number) => `<w:trPr><w:del w:id="${id}" w:author="A" w:date="2026-01-01T00:00:00Z"/></w:trPr>`;
  const row = (id: number) => `<w:tr>${mark(id)}<w:tc><w:p><w:r><w:t>x${id}</w:t></w:r></w:p></w:tc></w:tr>`;
  for (const ids of [[1, 2], [1, 1]]) {
    const arm = await openCommandEngine([], { bodyXml: `<w:tbl><w:tblGrid><w:gridCol w:w="2000"/></w:tblGrid>${ids.map(row).join('')}</w:tbl><w:p/>` });
    const payload = arm.engine.tablePayload('body', 0) as unknown as TablePayload;
    const at = (r: number) => ({ story: 'body', tableIndex: 0, row: r, column: 0 });
    console.log('REOPEN', ids, JSON.stringify(payload.rows.map(r => r.trPr?.trDel)), arm.engine.geometryReader.listRevisions().map(r => r.kind + r.revisionId), mergeMixesRowSuggestions(payload, { anchor: at(0), head: at(1) }));
  }
  expect(1).toBe(1);
}, TIMEOUT);
T
bun test --isolate $J/zz.test.ts 2>&1 | grep -A3 -E "REOPEN|error"; rm $J/zz.test.ts
echo "=== WITHOUT FIX"
cp $F /tmp/new.rs; git show $OLD:$F > /tmp/old.rs
python3 - <<'P'
k='#[cfg(test)]\nmod tests {'
o=open('/tmp/old.rs').read(); n=open('/tmp/new.rs').read()
assert o.count(k)==1==n.count(k)
open('crates/docx-edit/src/ops/table.rs','w').write(o[:o.index(k)]+n[n.index(k):])
P
rs
echo "every column only"; cp $F /tmp/red.rs; sed -i 's/for whole_table in \[true, false\]/for whole_table in [false]/' $F; rs; cp /tmp/red.rs $F
git checkout $OLD -- $J/residentCommandTables.ts $J/storyPlainText.ts $K/PagedEditor.tsx $K/yrsCommands.ts
w; t
