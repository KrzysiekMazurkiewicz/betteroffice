export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > wasm.log 2>&1; echo "RESULT $? wasm"
cat > packages/docx/src/yrs/diag.test.ts <<'T'
import { beforeAll, spyOn, test } from 'bun:test';
import * as enginePng from '../wasm/enginePng';
import { createYrsSession } from './index';
import { preloadEngines, stubBrowser } from './renderPngTestSupport';
import { rezipPartsToArrayBuffer, toBytes } from '../docx/rezip/parts';
beforeAll(preloadEngines);
const w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main', pr = 'http://schemas.openxmlformats.org/package/2006/relationships', r = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships', m = 'application/vnd.openxmlformats-officedocument.wordprocessingml';
const st = (id: string, name: string, size: string, a = '') => `<w:style w:type="paragraph"${a} w:styleId="${id}"><w:name w:val="${name}"/>${size}</w:style>`;
const sz = (n: number) => `<w:rPr><w:sz w:val="${n}"/></w:rPr>`;
const run = (t: string) => `<w:r><w:t>${t}</w:t></w:r>`;
const p = (c: string, pp = '') => `<w:p>${pp ? `<w:pPr>${pp}</w:pPr>` : ''}${c}</w:p>`;
const docx = (body: string) => new Uint8Array(rezipPartsToArrayBuffer(new Map([
  ['[Content_Types].xml', toBytes(`<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Override PartName="/word/document.xml" ContentType="${m}.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="${m}.styles+xml"/><Override PartName="/word/numbering.xml" ContentType="${m}.numbering+xml"/><Override PartName="/word/footnotes.xml" ContentType="${m}.footnotes+xml"/><Override PartName="/word/header1.xml" ContentType="${m}.header+xml"/></Types>`)],
  ['_rels/.rels', toBytes(`<Relationships xmlns="${pr}"><Relationship Id="rId1" Type="${r}/officeDocument" Target="word/document.xml"/></Relationships>`)],
  ['word/_rels/document.xml.rels', toBytes(`<Relationships xmlns="${pr}"><Relationship Id="rId1" Type="${r}/styles" Target="styles.xml"/><Relationship Id="rId2" Type="${r}/numbering" Target="numbering.xml"/><Relationship Id="rId3" Type="${r}/footnotes" Target="footnotes.xml"/><Relationship Id="rId4" Type="${r}/header" Target="header1.xml"/></Relationships>`)],
  ['word/styles.xml', toBytes(`<w:styles xmlns:w="${w}">${st('Base', 'Normal', sz(40), ' w:default="1"')}${st('Local', 'Normalny', sz(20))}${st('Child', 'Child', '<w:basedOn w:val="Base"/>')}</w:styles>`)],
  ['word/numbering.xml', toBytes(`<w:numbering xmlns:w="${w}"><w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/></w:lvl></w:abstractNum><w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num></w:numbering>`)],
  ['word/footnotes.xml', toBytes(`<w:footnotes xmlns:w="${w}"><w:footnote w:id="1">${p('<w:r><w:footnoteRef/></w:r>' + run('Note'))}</w:footnote></w:footnotes>`)],
  ['word/header1.xml', toBytes(`<w:hdr xmlns:w="${w}">${p(run('Head') + '<w:fldSimple w:instr=" PAGE "><w:r><w:t>1</w:t></w:r></w:fldSimple>')}</w:hdr>`)],
  ['word/document.xml', toBytes(`<w:document xmlns:w="${w}" xmlns:r="${r}" xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:wps="http://schemas.microsoft.com/office/word/2010/wordprocessingShape"><w:body>${body}<w:sectPr><w:headerReference w:type="default" r:id="rId4"/></w:sectPr></w:body></w:document>`)],
])));
const box = `<w:p><w:r><w:drawing><wp:inline><wp:extent cx="1828800" cy="914400"/><wp:docPr id="1" name="Box"/><a:graphic><a:graphicData uri="http://schemas.microsoft.com/office/word/2010/wordprocessingShape"><wps:wsp><wps:cNvSpPr txBox="1"/><wps:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="1828800" cy="914400"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></wps:spPr><wps:txbx><w:txbxContent>${p(run('Boxed'))}</w:txbxContent></wps:txbx><wps:bodyPr/></wps:wsp></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>`;
const all = (s: any) => { const l = s.paragraphs('body'); const a = l[0], z = l[l.length - 1]; return { story: 'body', start: { paraId: a.paraId, offset: 0 }, end: { paraId: z.paraId, offset: z.text?.length ?? 0 } }; };
const two = p(run('First')) + p(run('Second'));
const cases: [string, string, ((s: any) => void)?][] = [
  ['seeded', two], ['child', p(run('First'), '<w:pStyle w:val="Child"/>')],
  ['cleared', two, s => s.clearFormatting(all(s))],
  ['sizeNull', two, s => s.formatRange(all(s), { fontSize: null })],
  ['otherNull', two, s => s.formatRange(all(s), { other: { fontSize: null } })],
  ['typedInEmpty', p('') + p(run('After')), s => s.insertText({ story: 'body', paraId: s.paragraphs('body')[0].paraId, offset: 0 }, 'Typed')],
  ['typed', two, s => s.insertText({ story: 'body', paraId: s.paragraphs('body')[0].paraId, offset: 2 }, 'Typed')],
  ['split', two, s => { const q = s.paragraphs('body')[1].paraId; s.splitParagraph({ story: 'body', paraId: q, offset: 6 }); const l = s.paragraphs('body'); s.insertText({ story: 'body', paraId: l[2].paraId, offset: 0 }, 'New'); }],
  ['empties', p('') + p('') + p(run('After'))],
  ['list', p(run('Item'), '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="1"/></w:numPr>')],
  ['field', p('<w:fldSimple w:instr=" PAGE "><w:r><w:t>1</w:t></w:r></w:fldSimple>')],
  ['complexField', p('<w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText> PAGE </w:instrText></w:r><w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>1</w:t></w:r><w:r><w:fldChar w:fldCharType="end"/></w:r>')],
  ['math', p('<m:oMath><m:r><m:t>x+y</m:t></m:r></m:oMath>')],
  ['footnote', p(run('Text') + '<w:r><w:footnoteReference w:id="1"/></w:r>')],
  ['table', `<w:tbl><w:tblGrid><w:gridCol w:w="4000"/></w:tblGrid><w:tr><w:tc>${p(run('Cell'))}</w:tc></w:tr></w:tbl>` + p('')],
  ['newTable', p(run('One')), s => s.insertTable({ story: 'body', paraId: s.paragraphs('body')[0].paraId, offset: 3 }, 2, 2)],
  ['tab', p('<w:r><w:t>A</w:t><w:tab/><w:t>B</w:t></w:r>')],
  ['linebreak', p('<w:r><w:br/></w:r>') + p(run('After'))],
  ['textbox', box], ['sdt', p(`<w:sdt><w:sdtPr/><w:sdtContent>${run('Ctl')}</w:sdtContent></w:sdt>`)],
  ['deleted', p(`<w:del w:id="5" w:author="A">${'<w:r><w:delText>Gone</w:delText></w:r>'}</w:del>` + run('Kept'))],
  ['symbol', p('<w:r><w:sym w:font="Symbol" w:char="F0B7"/></w:r>')], ['hyphen', p('<w:r><w:noBreakHyphen/><w:softHyphen/><w:t>x</w:t></w:r>')],
];
const flat = (v: any): any[] => Array.isArray(v) ? v.flatMap(flat) : v && typeof v === 'object' ? [...(v.kind ? [[v.kind, v.text ?? '', v.size ?? v.font ?? '', Math.round((v.x ?? 0) * 10) / 10, Math.round((v.y ?? v.baseline ?? 0) * 10) / 10, v.height ?? '']] : []), ...Object.entries(v).filter(([k]) => k !== 'glyphs').flatMap(([, x]) => flat(x))] : [];
test('dump', async () => {
  for (const [name, body, edit] of cases) {
    stubBrowser();
    const s = await createYrsSession({ localizedNormalName: 'Normalny' });
    const d = spyOn(enginePng, 'renderPng');
    try { s.openDocx(docx(body), true); edit?.(s); await s.renderPng({ page: 0 }); console.log(`DUMP ${name} ${JSON.stringify(flat(d.mock.calls[0]![0].page))}`); }
    catch (e) { console.log(`DUMP ${name} ERROR ${String(e).slice(0, 200)}`); }
    finally { d.mockRestore(); s.destroy(); }
  }
}, 120000);
T
bun test packages/docx/src/yrs/diag.test.ts > new.log 2>&1; grep "^DUMP" new.log > new.txt
git checkout -q f86d20d23c42fee40cbfa09cf80448badbe57aa7 -- packages/docx/src/yrs/renderPng.ts
bun test packages/docx/src/yrs/diag.test.ts > old.log 2>&1; grep "^DUMP" old.log > old.txt
echo "== START"; wc -l new.txt old.txt; grep -h ERROR new.txt
while read -r _ n rest; do o=$(grep "^DUMP $n " old.txt); if [ "$o" = "DUMP $n $rest" ]; then echo "SAME $n ${rest:0:160}"; else echo "DIFF $n"; echo "  named   ${rest:0:420}"; echo "  unnamed ${o:0:440}"; fi; done < new.txt
echo "== END"
