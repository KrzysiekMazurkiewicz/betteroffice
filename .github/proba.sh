unset CARGO_PROFILE_RELEASE_CODEGEN_UNITS
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
T=packages/docx/src/yrs/zzMatrix.test.ts; cat > /tmp/m.ts <<'EOX'
// Same edits in a header, a footnote, a hyperlink, beside a comment and in long documents (time).
import { beforeAll, test } from 'bun:test';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { rezipPartsToArrayBuffer, toBytes } from '../docx/rezip/parts';
import { preloadEditWasm } from '../wasm/edit';
import { preloadOpcWasm, unzipContainer } from '../wasm/opc';
import { createYrsSession, saveYrsDocx, type YrsSession } from './index';
const W = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"';
const R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const ML = 'application/vnd.openxmlformats-officedocument.wordprocessingml.';
beforeAll(async () => {
  await preloadEditWasm(new Uint8Array(readFileSync(process.env.WASM ?? resolve(import.meta.dir, '../wasm/generated/edit/docx_edit_bg.wasm'))));
  await preloadOpcWasm(new Uint8Array(readFileSync(resolve(import.meta.dir, '../wasm/generated/opc/ooxml_opc_bg.wasm'))));
}, 30_000);
const t = (v: string, p = '') => `<w:r>${p && `<w:rPr>${p}</w:rPr>`}<w:t xml:space="preserve">${v}</w:t></w:r>`;
const p = (c: string, id: string, ppr = '') => `<w:p w14:paraId="${id}">${ppr}${c}</w:p>`;
function pkg(body: string, header = '', note = ''): Uint8Array {
  const m = new Map<string, Uint8Array>(); const a = (n: string, c: string) => m.set(n, toBytes(c));
  a('[Content_Types].xml', `<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>${[['document', 'document.main'], ['styles', 'styles'], ['header1', 'header'], ['footnotes', 'footnotes'], ['comments', 'comments']].map(([n, k]) => `<Override PartName="/word/${n}.xml" ContentType="${ML}${k}+xml"/>`).join('')}</Types>`);
  a('_rels/.rels', `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="doc" Type="${R}/officeDocument" Target="word/document.xml"/></Relationships>`);
  a('word/_rels/document.xml.rels', `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="s" Type="${R}/styles" Target="styles.xml"/><Relationship Id="h" Type="${R}/header" Target="header1.xml"/><Relationship Id="f" Type="${R}/footnotes" Target="footnotes.xml"/><Relationship Id="c" Type="${R}/comments" Target="comments.xml"/></Relationships>`);
  a('word/styles.xml', `<w:styles ${W}><w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style></w:styles>`);
  a('word/comments.xml', `<w:comments ${W}><w:comment w:id="1" w:author="A"><w:p>${t('c')}</w:p></w:comment></w:comments>`);
  a('word/header1.xml', `<w:hdr ${W}>${header || p('', '0A0000AA')}</w:hdr>`);
  a('word/footnotes.xml', `<w:footnotes ${W}><w:footnote w:type="separator" w:id="-1"><w:p><w:r><w:separator/></w:r></w:p></w:footnote><w:footnote w:type="continuationSeparator" w:id="0"><w:p><w:r><w:continuationSeparator/></w:r></w:p></w:footnote><w:footnote w:id="1">${note || p('', '0A0000AB')}</w:footnote></w:footnotes>`);
  a('word/document.xml', `<w:document ${W}><w:body>${body}<w:sectPr><w:headerReference w:type="default" r:id="h"/></w:sectPr></w:body></w:document>`);
  return new Uint8Array(rezipPartsToArrayBuffer(m));
}

type T = Record<string, string>;
const tc = (span: number, m: '' | 'r' | 'c', body: string, extra = '') => `<w:tc><w:tcPr><w:tcW w:w="${2000 * span}" w:type="dxa"/>${span > 1 ? `<w:gridSpan w:val="${span}"/>` : ''}${m === 'r' ? '<w:vMerge w:val="restart"/>' : m === 'c' ? '<w:vMerge/>' : ''}${extra}</w:tcPr>${body}</w:tc>`;
const tr = (cells: string, pr = '') => `<w:tr>${pr && `<w:trPr>${pr}</w:trPr>`}${cells}</w:tr>`;
const tbl = (rows: string, cols = 2) => `<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/></w:tblPr><w:tblGrid>${'<w:gridCol w:w="2000"/>'.repeat(cols)}</w:tblGrid>${rows}</w:tbl>`;
let n = 0; const P = (c = '', ppr = '') => p(c, (0x0c000000 + ++n).toString(16).toUpperCase().padStart(8, '0'), ppr);
const own = () => tc(2, 'r', P(t('M'))), cov = (b = P(), x = '') => tc(2, 'c', b, x), plain = () => tr(tc(1, '', P(t('a'))) + tc(1, '', P(t('b'))));
const INS = '<w:ins w:id="70" w:author="Ann" w:date="2026-01-01T00:00:00Z"/>', DEL = '<w:del w:id="71" w:author="Ann" w:date="2026-01-01T00:00:00Z"/>';
const TABLES: T = {
  basic: tbl(tr(own()) + tr(cov()) + plain()),
  last: tbl(plain() + tr(own()) + tr(cov())),
  three: tbl(tr(own()) + tr(cov()) + tr(cov()) + plain()),
  twoCols: tbl(tr(tc(1, 'r', P(t('M'))) + tc(1, 'r', P(t('N')))) + tr(tc(1, 'c', P()) + tc(1, 'c', P())) + plain()),
  styled: tbl(tr(own()) + tr(cov(P('', '<w:pPr><w:jc w:val="center"/><w:rPr><w:b/><w:sz w:val="40"/></w:rPr></w:pPr>'), '<w:tcBorders><w:bottom w:val="single" w:sz="24" w:space="0" w:color="FF0000"/></w:tcBorders><w:shd w:val="clear" w:color="auto" w:fill="00FF00"/>')) + plain()),
  height: tbl(tr(own()) + tr(cov(), '<w:cantSplit/><w:trHeight w:val="900" w:hRule="exact"/>') + plain()),
  header: tbl(tr(own(), '<w:tblHeader/>') + tr(cov(), '<w:tblHeader/>') + plain()),
  covRowIns: tbl(tr(own()) + tr(cov(), INS) + plain()),
  covRowDel: tbl(tr(own()) + tr(cov(), DEL) + plain()),
  ownRowDel: tbl(tr(own(), DEL) + tr(cov()) + plain()),
  ownRowIns: tbl(tr(own(), INS) + tr(cov()) + plain()),
  bothIns: tbl(tr(own(), INS) + tr(cov(), INS) + plain()),
  bothDel: tbl(tr(own(), DEL) + tr(cov(), DEL) + plain()),
  markIns: tbl(tr(own()) + tr(cov(P('', `<w:pPr><w:rPr>${INS}</w:rPr></w:pPr>`))) + plain()),
  trPrChange: tbl(tr(own()) + tr(cov(), '<w:trHeight w:val="500"/><w:trPrChange w:id="72" w:author="Ann"><w:trPr/></w:trPrChange>') + plain()),
  sect: tbl(tr(own()) + tr(cov(P() + P())) + plain()),
  marker: tbl(tr(own()) + '<w:bookmarkStart w:id="5" w:name="bm"/>' + tr(cov()) + '<w:bookmarkEnd w:id="5"/>' + plain()),
  whole: tbl(tr(own()) + tr(cov())),
  nested: tbl(tr(tc(2, '', tbl(tr(own()) + tr(cov()) + plain()) + P())) + plain()),
  text: tbl(tr(own()) + tr(cov(P(t('kept')))) + plain()),
  wholePPrChange: tbl(tr(own()) + tr(cov(P('', '<w:pPr><w:jc w:val="center"/><w:pPrChange w:id="73" w:author="Ann"><w:pPr/></w:pPrChange></w:pPr>'))) + plain()),
  markDel: tbl(tr(own()) + tr(cov(P('', `<w:pPr><w:rPr>${DEL}</w:rPr></w:pPr>`))) + plain()),
  sameIds: tbl(tr(own(), DEL) + tr(cov(), DEL) + plain()),
  otherIds: tbl(tr(own(), DEL) + tr(cov(), DEL.replace('71', '75')) + plain()),
  unevenEnd: tbl(tr(tc(1, 'r', P(t('M'))) + tc(1, 'r', P(t('N')))) + tr(tc(1, 'c', P()) + tc(1, 'c', P())) + tr(tc(1, 'c', P()) + tc(1, '', P(t('a')))) + plain()),
  unevenStart: tbl(tr(tc(1, 'r', P(t('M'))) + tc(1, '', P(t('a')))) + tr(tc(1, 'c', P()) + tc(1, 'r', P(t('N')))) + tr(tc(1, 'c', P()) + tc(1, 'c', P())) + plain()),
  two: tbl(tr(own()) + tr(cov()) + plain()) + P(t('mid')) + tbl(plain() + tr(own()) + tr(cov())),
  partial: tbl(tr(tc(1, 'r', P(t('M'))) + tc(1, '', P(t('a')))) + tr(tc(1, 'c', P()) + tc(1, '', P(t('o')))) + plain()),
};
const at = (row: number, column = 0, tableIndex = 0, story = 'body') => ({ story, tableIndex, row, column });
const type = (s: YrsSession, letter: string, v = 'Z') => { for (const story of s.storyIds()) for (const q of s.paragraphs(story)) { const g = s.paragraphSegments(story, q.paraId!) as any[] | undefined; if (g?.some((x) => x.text === letter)) { s.insertText({ story, paraId: q.paraId!, offset: 0 }, v); return; } } throw new Error('no text ' + letter); };
const EDITS: Record<string, (s: YrsSession) => void> = {
  none: (s) => type(s, 'before'), typeOwner: (s) => type(s, 'M'), typeOther: (s) => type(s, 'a'),
  rowBelow0: (s) => void s.insertRow(at(0), 'below'), rowAbove0: (s) => void s.insertRow(at(0), 'above'), rowBelow1: (s) => void s.insertRow(at(1), 'below'), rowBelow2: (s) => void s.insertRow(at(2), 'below'), rowAbove2: (s) => void s.insertRow(at(2), 'above'),
  rowBelow0Tracked: (s) => void s.insertRow(at(0), 'below', { name: 'Bob', date: '2026-01-01T00:00:00Z' } as any),
  colRight: (s) => void s.insertColumn(at(0), 'right'), colRight2: (s) => void s.insertColumn(at(2, 1), 'right'),
  delRow0: (s) => void s.deleteRow({ anchor: at(0), head: at(0) }), delRow1: (s) => void s.deleteRow({ anchor: at(1), head: at(1) }), delRow2: (s) => void s.deleteRow({ anchor: at(2), head: at(2) }),
  delRow0Tracked: (s) => void s.deleteRow({ anchor: at(0), head: at(0) }, { name: 'Bob', date: '2026-01-01T00:00:00Z' } as any),
  delCol: (s) => void s.deleteColumn({ anchor: at(2, 0), head: at(2, 0) }), split: (s) => void s.splitCell(at(0)),
  border: (s) => void s.setCellBorders({ anchor: at(0), head: at(0) }, { bottom: { style: 'single', size: 8, color: { rgb: '0000FF' } } } as any),
  shade: (s) => void s.setCellShading({ anchor: at(0), head: at(0) }, 'FFFF00'),
  accept: (s) => { for (let i = 0; i < 9; i++) { const r = s.listRevisions()[0]; if (!r) break; s.acceptChange((r as any).target ?? { revisionId: (r as any).revisionId }); } },
  reject: (s) => { for (let i = 0; i < 9; i++) { const r = s.listRevisions()[0]; if (!r) break; s.rejectChange((r as any).target ?? { revisionId: (r as any).revisionId }); } },
  rowUndo: (s) => { s.insertRow(at(0), 'below'); s.undo(); type(s, 'M'); }, delUndo: (s) => { s.deleteRow({ anchor: at(0), head: at(0) }); s.undo(); type(s, 'M'); },
};
const para = (s: YrsSession, letter: string) => { for (const story of s.storyIds()) for (const q of s.paragraphs(story)) { const g = s.paragraphSegments(story, q.paraId!) as any[] | undefined; if (g?.some((x) => x.text === letter)) return { story, paraId: q.paraId! }; } throw new Error('no text ' + letter); };
Object.assign(EDITS, {
  rowAbove1: (s: YrsSession) => void s.insertRow(at(1), 'above'), delRow21: (s: YrsSession) => void s.deleteRow({ anchor: at(2, 1), head: at(2, 1) }), delRow11: (s: YrsSession) => void s.deleteRow({ anchor: at(1, 1), head: at(1, 1) }), delRow01: (s: YrsSession) => void s.deleteRow({ anchor: at(0, 1), head: at(0, 1) }),
  rowBelow11: (s: YrsSession) => void s.insertRow(at(1, 1), 'below'), rowBelow21: (s: YrsSession) => void s.insertRow(at(2, 1), 'below'), rowAbove11: (s: YrsSession) => void s.insertRow(at(1, 1), 'above'), rowAbove21: (s: YrsSession) => void s.insertRow(at(2, 1), 'above'),
  delRows12: (s: YrsSession) => void s.deleteRow({ anchor: at(1), head: at(2) }),
  enterOwner: (s: YrsSession) => void s.splitParagraph({ ...para(s, 'M'), offset: 1 }), enterOther: (s: YrsSession) => void s.splitParagraph({ ...para(s, 'a'), offset: 1 }), enterBefore: (s: YrsSession) => void s.splitParagraph({ ...para(s, 'before'), offset: 6 }), enterAfter: (s: YrsSession) => void s.splitParagraph({ ...para(s, 'after'), offset: 0 }),
  enterTwice: (s: YrsSession) => { s.splitParagraph({ ...para(s, 'M'), offset: 1 }); s.insertRow(at(0), 'below'); }, accept1: (s: YrsSession) => { const r = s.listRevisions()[0]; if (r) s.acceptChange((r as any).target ?? { revisionId: (r as any).revisionId }); }, reject1: (s: YrsSession) => { const r = s.listRevisions()[0]; if (r) s.rejectChange((r as any).target ?? { revisionId: (r as any).revisionId }); },
  trackDelAccept: (s: YrsSession) => { s.deleteRow({ anchor: at(0), head: at(0) }, { name: 'Bob', date: '2026-01-01T00:00:00Z' } as any); for (let i = 0; i < 9; i++) { const r = s.listRevisions()[0]; if (!r) break; s.acceptChange((r as any).target ?? { revisionId: (r as any).revisionId }); } },
  twoEdits: (s: YrsSession) => { s.insertRow(at(0), 'below'); s.deleteRow({ anchor: at(3), head: at(3) }); },
});
const short = (x: string) => x.replace(/<\/?w:/g, (m) => m[1] === '/' ? '</' : '<').replace(/ xmlns:\w+="[^"]*"| w14:paraId="[^"]*"| w14:textId="[^"]*"| w:date="[^"]*"| xml:space="preserve"/g, '').replace(/ w:/g, ' ').replace(/<tcW[^>]*>/g, '');
const invalid = (xml: string) => { const bad: string[] = []; for (const r of xml.match(/<w:tr[ >](?:(?!<w:tr[ >])[\s\S])*?<\/w:tr>|<w:tr\/>/g) ?? []) if (!r.includes('<w:tc>')) bad.push('row without cells'); for (const c of xml.match(/<w:tc>(?:(?!<w:tc>)[\s\S])*?<\/w:tc>/g) ?? []) if (!/<w:p[ >\/]/.test(c)) bad.push('cell without paragraph'); if (/<w:tbl>(?:(?!<w:tr)[\s\S])*<\/w:tbl>/.test(xml)) bad.push('table without rows'); return bad; };
const txt = (v: any): string => typeof v === 'string' ? '' : Array.isArray(v) ? v.map(txt).join('') : v && typeof v === 'object' ? (typeof v.text === 'string' ? v.text : '') + Object.entries(v).filter(([k]) => /^(blocks|runs|content|inlines|cells|rows|children)$/.test(k)).map(([, x]) => txt(x)).join('') : '';
const model = (s: YrsSession) => JSON.stringify((s.yrsBlocksForStory('body') as any[]).filter((b) => b.kind === 'table').map((b) => b.rows.map((r: any) => r.cells.map((c: any) => `${c.rowSpan ?? 1}x${c.colSpan ?? 1}:${txt(c.blocks)}`).join('|'))));

const far = `<w:p w14:paraId="0A000001" w:rsidR="00AB12CD" w:rsidRDefault="00AB12CD"><w:r w:rsidRPr="00EE0011">${'<w:t>far</w:t>'}</w:r></w:p>`
  + `<w:p w14:paraId="0A000002"><w:r><w:fldChar w:fldCharType="begin"><w:fldData xml:space="preserve">SECRET64</w:fldData></w:fldChar></w:r><w:r><w:instrText xml:space="preserve"> ADDIN X </w:instrText></w:r><w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>res</w:t></w:r><w:r><w:fldChar w:fldCharType="end"/></w:r></w:p>`;

test('matrix', async () => {
  const out: Record<string, unknown> = {};
  for (const [name, xml] of Object.entries(TABLES)) for (const [en, edit] of Object.entries(EDITS)) {
    const s = await createYrsSession(); s.openDocx(pkg(P(t('before')) + far + xml + P(t('after'))), true);
    const revs = s.listRevisions().length;
    try { edit(s); const live = model(s); const left = s.listRevisions().length;
      const bytes = new Uint8Array((await saveYrsDocx(s, { updateModifiedDate: false }) as any).bytes); const doc = new TextDecoder().decode(unzipContainer(bytes)['word/document.xml']);
      const again = await createYrsSession(); again.openDocx(bytes, true);
      out[name + ' / ' + en] = { revs, left, fld: doc.includes('SECRET64'), red: doc.includes('00FF00'), marks: (doc.match(/<w:(ins|del|pPrChange|trPrChange)\b/g) ?? []).length, bad: invalid(doc), same: live === model(again), live, saved: short(/<w:tbl>[\s\S]*<\/w:tbl>/.exec(doc)?.[0] ?? '') }; again.destroy();
    } catch (e) { out[name + ' / ' + en] = { error: String(e).slice(0, 160) }; }
    s.destroy();
  }
  require('node:fs').writeFileSync(process.env.OUT!, JSON.stringify(out, null, 1));
}, 600_000);

EOX
go() { cp /tmp/m.ts $T; bun run build:docx-wasm > /tmp/b.log 2>&1 || { echo BUILD FAILED $1; tail -20 /tmp/b.log; }; OUT=/tmp/$1.json bun test --isolate ./$T 2>&1 | grep -aE '^ *[0-9]+ (pass|fail)|error:'; }
go pr
git fetch -q https://github.com/openooxml/betteroffice 93bd52f3b01ec65b53c4a8af0cb2851b925aadfa; git checkout -q 93bd52f3b01ec65b53c4a8af0cb2851b925aadfa -- crates packages/docx/src || echo CHECKOUT FAILED
go main
python3 - <<'EOP'
import json
a=json.load(open('/tmp/pr.json'));b=json.load(open('/tmp/main.json'))
from collections import defaultdict
G=defaultdict(list)
for k in b:
    x,y=a[k],b[k]
    if ('error' in x)!=('error' in y): G['error pr '+str(x.get('error'))[:90]+' | main '+str(y.get('error'))[:90]].append(k);continue
    if 'error' in x: continue
    for f in ('fld','red','left','bad','same'):
        if x[f]!=y[f]: G[f'{f}: pr {x[f]} main {y[f]}'].append(k)
print('CMP',len(a),len(b))
for g,v in G.items(): print('CMP ##',g,len(v),', '.join(v))
print('CMP fld lost with the table still there, pr only:',[k for k in b if a[k].get('fld') is False and b[k].get('fld') and a[k].get('saved')])
print('CMP red lost with the row still there, pr only:',[k for k in b if a[k].get('red') is False and b[k].get('red') and a[k].get('saved','').count('vMerge')>1])

for tok in ['>M<','>N<','jc val="center"','trHeight','cantSplit','tblHeader','<shd','<tcBorders','sz val="40"','bookmarkStart','>kept<','>a<','>b<']:
    v=[k for k in b if tok in b[k].get('saved','') and tok not in a[k].get('saved','') and 'error' not in a[k]]
    if v: print('CMP lost',tok,len(v),', '.join(v))
print('CMP errors',sum('error' in x for x in a.values()),sum('error' in x for x in b.values()))

EOP
