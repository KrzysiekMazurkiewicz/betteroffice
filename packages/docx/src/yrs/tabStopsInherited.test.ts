import { afterEach, beforeAll, describe, expect, it } from 'bun:test';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { parseDocx } from '../docx';
import { toBytes } from '../docx/rezip/parts';
import type { TabStop } from '../types/document';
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
  style('Child', 'Entry', tab(600, 'clear'), tab(1000)) + '</w:styles>';

function fixture(ppr: string): Uint8Array {
  return buildDocxFromParts(new Map([
    ['word/_rels/document.xml.rels', toBytes('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
      `<Relationship Id="rIdStyles" Type="${R}/styles" Target="styles.xml"/></Relationships>`)],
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

async function open(bytes: Uint8Array): Promise<YrsSession> {
  const session = await createYrsSession();
  owned.push(session);
  session.openDocx(bytes.slice(), true);
  return session;
}

async function project(bytes: Uint8Array): Promise<YrsSession> {
  const document = await parseDocx(bytes.slice().buffer, { preloadFonts: false });
  const session = await createYrsSession();
  owned.push(session);
  documentToYrs(session, document);
  return session;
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

const CASES: [string, string, TabStop[], TabStop[]][] = [
  ['a stop added over a style', `<w:pStyle w:val="Entry"/>${tabsXml(tab(2000))}`, [tab(2000)],
    [tab(600), tab(2000), tab(5000), PAGE]],
  ['a stop cleared over a style', `<w:pStyle w:val="Entry"/>${tabsXml(tab(600, 'clear'))}`, [tab(600, 'clear')],
    [tab(600, 'clear'), tab(5000), PAGE]],
  ['a stop cleared and set again at one place', `<w:pStyle w:val="Entry"/>${tabsXml(tab(600, 'clear'), tab(600, 'left', 'dot'))}`,
    [tab(600, 'clear'), tab(600, 'left', 'dot')], [tab(600, 'clear'), tab(600, 'left', 'dot'), tab(5000), PAGE]],
  ['a style that clears a stop of its parent', '<w:pStyle w:val="Child"/>', [],
    [tab(600, 'clear'), tab(1000), tab(5000), PAGE]],
  ['a stop cleared in the paragraph and one in its style', `<w:pStyle w:val="Child"/>${tabsXml(tab(1000, 'clear'))}`, [tab(1000, 'clear')],
    [tab(600, 'clear'), tab(1000, 'clear'), tab(5000), PAGE]],
];

describe.each(CASES)('%s', (_name, ppr, own, effective) => {
  it.each([['opened', open], ['projected', project]] as const)('keeps the other inherited stops when %s', async (_route, load) => {
    const session = await load(fixture(ppr));
    expect(shown(session)).toEqual(effective);
  });

  it('is saved as it was and reads the same again', async () => {
    const session = await open(fixture(ppr));
    session.setParagraphAttrs(first(session), { alignment: 'both' });
    const saved = await save(session);
    expect(written(saved).own).toEqual(own);
    expect(shown(await open(saved))).toEqual(effective);
  });

  it('comes back when a suggestion is saved, opened and rejected', async () => {
    const session = await open(fixture(ppr));
    session.setParagraphAttrs(first(session), { tabs: [tab(3000)] }, BY);
    const suggested = await save(session);
    const again = await open(suggested);
    again.rejectChange(all(again));
    expect(shown(again)).toEqual(effective);
    const rejected = await save(again);
    expect(shown(await open(rejected))).toEqual(effective);
  });
});

it('the earlier formatting of a suggestion lists only the stops of the paragraph', async () => {
  const session = await open(fixture(`<w:pStyle w:val="Entry"/>${tabsXml(tab(2000))}`));
  session.setParagraphAttrs(first(session), { alignment: 'center' }, BY);
  expect(written(await save(session))).toEqual({ own: [tab(2000)], earlier: [tab(2000)] });
});

it.each([['with stops', tabsXml(tab(2000)), [tab(600), tab(2000), tab(5000), PAGE]], ['without stops', '', [tab(600), tab(5000), PAGE]]] as const)(
  'rejecting a change read from a file %s shows the inherited stops', async (_name, earlier, effective) => {
    const change = `<w:pPrChange w:id="7" w:author="Ann"><w:pPr><w:pStyle w:val="Entry"/>${earlier}</w:pPr></w:pPrChange>`;
    const session = await open(fixture(`<w:pStyle w:val="Entry"/>${tabsXml(tab(3000))}${change}`));
    session.rejectChange(all(session));
    expect(shown(session)).toEqual([...effective]);
    expect(shown(await open(await save(session)))).toEqual([...effective]);
  });

it('a removed stop of a parent style stays removed', async () => {
  const session = await open(fixture('<w:pStyle w:val="Child"/>'));
  session.setParagraphAttrs(first(session), { tabs: [tab(1000), tab(5000)] });
  const reopened = await open(await save(session));
  expect(shown(reopened)!.filter(({ alignment }) => alignment !== 'clear')).toEqual([tab(1000), tab(5000)]);
});
