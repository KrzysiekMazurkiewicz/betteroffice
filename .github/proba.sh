set -u
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
Y=packages/docx/src/yrs
SRC="crates/docx-edit/src/ops/paragraph.rs crates/docx-edit/src/ops/resolve.rs"
cat > $Y/zzNum.test.ts <<'EOT'
import { afterEach, beforeAll, describe, expect, it } from 'bun:test';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { parseDocx } from '../docx';
import { toBytes } from '../docx/rezip/parts';
import { buildResidentRegionLayoutRequest } from '../editor/computeLayout';
import { applyFrameDelta, decodeFrameDelta } from '../layout/render/frameDelta';
import type { Document, TabStop } from '../types/document';
import { preloadOpcWasm, unzipContainer } from '../wasm/opc';
import { preloadParseWasm } from '../wasm/parse';
import { documentToYrs } from './documentToYrs';
import { createYrsSession, saveYrsDocx, type YrsSession } from './index';
import { buildDocxFromParts, preloadSeedParityWasm } from './projectionParity.support';

const W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const BY = { name: 'Ann', date: '2026-01-01T00:00:00Z' };

const tab = (position: number, alignment: TabStop['alignment'] = 'left', leader?: TabStop['leader']): TabStop =>
  ({ position, alignment, ...(leader ? { leader } : {}) });
const tabsXml = (...stops: TabStop[]) => `<w:tabs>${stops.map(({ position, alignment, leader }) =>
  `<w:tab w:val="${alignment}"${leader ? ` w:leader="${leader}"` : ''} w:pos="${position}"/>`).join('')}</w:tabs>`;

const PAGE = tab(7200, 'right', 'dot');
const style = (id: string, basedOn: string, ...stops: TabStop[]) =>
  `<w:style w:type="paragraph" w:styleId="${id}"><w:name w:val="${id}"/><w:basedOn w:val="${basedOn}"/><w:pPr>${tabsXml(...stops)}</w:pPr></w:style>`;
const STYLES = `<w:styles xmlns:w="${W}"><w:docDefaults><w:pPrDefault><w:pPr>${tabsXml(tab(5000))}</w:pPr></w:pPrDefault></w:docDefaults>` +
  '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>' +
  style('Entry', 'Normal', tab(600), PAGE) +
  style('Child', 'Entry', tab(600, 'clear'), tab(1000)) +
  `<w:style w:type="paragraph" w:styleId="Lead"><w:name w:val="Lead"/><w:pPr>${tabsXml(tab(1500))}<w:spacing w:before="240"/><w:jc w:val="center"/></w:pPr>` +
  '<w:rPr><w:b/><w:sz w:val="40"/></w:rPr></w:style><w:style w:type="paragraph" w:styleId="Num"><w:name w:val="Num"/><w:pPr><w:numPr><w:numId w:val="1"/></w:numPr></w:pPr></w:style></w:styles>';

function fixture(ppr: string): Uint8Array {
  return buildDocxFromParts(new Map([
    ['word/numbering.xml', toBytes(`<w:numbering xmlns:w="${W}"><w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/><w:pPr><w:ind w:left="720" w:hanging="360"/></w:pPr></w:lvl></w:abstractNum><w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num></w:numbering>`)],
    ['word/_rels/document.xml.rels', toBytes('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
      `<Relationship Id="rIdStyles" Type="${R}/styles" Target="styles.xml"/><Relationship Id="rIdNum" Type="${R}/numbering" Target="numbering.xml"/></Relationships>`)],
    ['word/styles.xml', toBytes(STYLES)],
    ['word/document.xml', toBytes(`<w:document xmlns:w="${W}"><w:body><w:p><w:pPr>${ppr}</w:pPr><w:r><w:t>A</w:t><w:tab/><w:t>B</w:t></w:r></w:p>` +
      '<w:p><w:r><w:t>Two</w:t></w:r></w:p><w:sectPr><w:pgSz w:w="12240" w:h="15840"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/></w:sectPr></w:body></w:document>')],
  ]));
}

const owned: YrsSession[] = [];
afterEach(() => {
  for (const session of owned.splice(0)) session.destroy();
});

const wasm = (file: string) => new Uint8Array(readFileSync(resolve(import.meta.dir, '../wasm/generated', file)));
beforeAll(async () => {
  await preloadSeedParityWasm();
  await preloadOpcWasm(wasm('opc/ooxml_opc_bg.wasm'));
  await preloadParseWasm(wasm('parse/docx_parse_bg.wasm'));
}, 30_000);

async function open(bytes: Uint8Array): Promise<{ session: YrsSession; document: Document }> {
  const session = await createYrsSession();
  owned.push(session);
  return { session, document: session.openDocx(bytes.slice(), true).document };
}

async function project(bytes: Uint8Array): Promise<{ session: YrsSession; document: Document }> {
  const document = await parseDocx(bytes.slice().buffer, { preloadFonts: false });
  const session = await createYrsSession();
  owned.push(session);
  documentToYrs(session, document);
  return { session, document };
}

const shown = (session: YrsSession) => session.paragraphs('body')[0]!.properties.tabs as TabStop[] | undefined;
const all = (session: YrsSession) => {
  const [start, end] = session.paragraphs('body').map(({ paraId }) => ({ paraId, offset: 0 }));
  return { story: 'body', start: start!, end: end! };
};
const first = (session: YrsSession) => ({ story: 'body', start: all(session).start, end: all(session).start });
const save = async (session: YrsSession) => (await saveYrsDocx(session)).bytes;

/** The stops written for the paragraph itself and for its earlier formatting. */
function written(bytes: Uint8Array): { own: TabStop[]; earlier: TabStop[] } {
  const xml = new TextDecoder().decode(unzipContainer(bytes)['word/document.xml']).match(/<w:p\b[^>]*>[\s\S]*?<\/w:p>/)![0];
  const change = xml.match(/<w:pPrChange .*<\/w:pPrChange>/)?.[0] ?? '';
  const stops = (part: string) => [...part.matchAll(/<w:tab [^>]*w:pos=[^>]*>/g)].map(([element]) => {
    const value = (name: string) => element.match(new RegExp(`w:${name}="([^"]*)"`))?.[1];
    return tab(Number(value('pos')), value('val') as TabStop['alignment'], value('leader') as TabStop['leader']);
  });
  return { own: stops(xml.replace(change, '')), earlier: stops(change) };
}

/** Distance in twips from the left margin to the text behind the tab, as laid out for the page. */
function textAfterTab(session: YrsSession, document: Document): number {
  const request = buildResidentRegionLayoutRequest(document, 24, {});
  const fontChains: Record<string, number[]> = {};
  request.measurement = { fontChains, defaults: { fontSize: 11, fontFamily: 'Calibri' },
    compat: { compatibilityMode: 15, noLeading: false, doNotExpandShiftReturn: false }, authoritativeShaping: true };
  const requirements = JSON.parse(session.layoutFontRequirementsJson(JSON.stringify(request))) as { key: string }[];
  const font = session.registerFont(new Uint8Array(readFileSync(
    resolve(import.meta.dir, '../../../../crates/ooxml-text/tests/fonts/LiberationSans-Regular.ttf'))));
  for (const { key } of requirements) fontChains[key] = [font];
  session.layoutDocumentWithRegionsRetainedJson(JSON.stringify(request));
  const frame = applyFrameDelta(null, decodeFrameDelta(session.buildDisplayListFrame(JSON.stringify({ fontChains }), 0)));
  for (const primitive of frame.displayList.pages[0]!.primitives) {
    if (primitive.kind === 'glyphRun' && primitive.text === 'B') return Math.round(primitive.glyphs[0]!.x * 15) - 1440;
    if (primitive.kind === 'text' && primitive.text === 'B') return Math.round(primitive.x * 15) - 1440;
  }
  throw new Error('Expected the text behind the tab');
}

const CASES: [string, string, TabStop[], TabStop[], number][] = [
  ['a stop added over a style', `<w:pStyle w:val="Entry"/>${tabsXml(tab(2000))}`, [tab(2000)],
    [tab(600), tab(2000), tab(5000), PAGE], 600],
  ['a stop cleared over a style', `<w:pStyle w:val="Entry"/>${tabsXml(tab(600, 'clear'))}`, [tab(600, 'clear')],
    [tab(600, 'clear'), tab(5000), PAGE], 5000],
  ['a stop cleared and set again at one place', `<w:pStyle w:val="Entry"/>${tabsXml(tab(600, 'clear'), tab(600, 'left', 'dot'))}`,
    [tab(600, 'clear'), tab(600, 'left', 'dot')], [tab(600, 'clear'), tab(600, 'left', 'dot'), tab(5000), PAGE], 600],
  ['a style that clears a stop of its parent', '<w:pStyle w:val="Child"/>', [],
    [tab(600, 'clear'), tab(1000), tab(5000), PAGE], 1000],
  ['a stop cleared in the paragraph and one in its style', `<w:pStyle w:val="Child"/>${tabsXml(tab(1000, 'clear'))}`, [tab(1000, 'clear')],
    [tab(600, 'clear'), tab(1000, 'clear'), tab(5000), PAGE], 5000],
];


const E='<w:pStyle w:val="Entry"/>',L='<w:pStyle w:val="Lead"/>',N='<w:pStyle w:val="Num"/>',D='<w:numPr><w:ilvl w:val="0"/><w:numId w:val="1"/></w:numPr>';
it.each([['num to lead',L,N],['lead to num',N,L],['direct list kept',L+D,E+D],['direct list back',L,E+D],['direct list gone',L+D,E]])('X %s', async (n, cur, ear) => {
  for (const [route, load] of [['open', open], ['project', project]] as const) {
    const a=(await load(fixture(cur+`<w:pPrChange w:id="7" w:author="Ann"><w:pPr>${ear}</w:pPr></w:pPrChange>`))).session, b=(await load(fixture(ear))).session;
    a.rejectChange(all(a));
    const x=a.paragraphs('body')[0]!.properties as any, y=b.paragraphs('body')[0]!.properties as any;
    const diff=[...new Set([...Object.keys(x),...Object.keys(y)])].filter(k=>JSON.stringify(x[k])!==JSON.stringify(y[k]) && !/paraId/i.test(k)).map(k=>[k,x[k]??null,y[k]??null]);
    let xml=''; if (route==='open') xml=new TextDecoder().decode(unzipContainer(await save(a))['word/document.xml']).match(/<w:p\b[^>]*>.*?<\/w:p>/s)![0];
    console.log('XX',n,route,Bun.deepEquals(a.yrsBlocksForStory('body'),b.yrsBlocksForStory('body')),JSON.stringify(diff).slice(0,900),xml);
  }
});
EOT
t() { echo "=== $1"; shift; bun test --isolate "$@" 2>&1 | grep -E '^\(fail\)|^XX|^ *[0-9]+ (pass|fail)|^error|^[-+] ' | cut -c1-1500 | head -${H:-90}; }
b() { bun run build:docx-wasm > build.log 2>&1; echo "build $?"; grep -E '^(error|warning)' -A9 build.log | head -60; }
cargo fmt --all; git diff -- crates | head -80
b; t FIX $Y/tabStopsSave.test.ts $Y/tabStopsInherited.test.ts; t NUM $Y/zzNum.test.ts
git checkout b248b1c0015fb13555e4e84a4db14f790baebdf1 -- $SRC; b; H=14 t WITHOUT $Y/tabStopsInherited.test.ts; t NUM-WITHOUT $Y/zzNum.test.ts
