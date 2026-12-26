export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
Y=packages/docx/src/yrs
echo "== betteroffice-docx"; cargo test --locked --no-fail-fast -p betteroffice-docx 2>&1 | grep -E '^test result|FAILED|panicked|^error'
echo "== engine"; bun run build:docx-wasm > /tmp/w.log 2>&1; echo "wasm $?"
echo "== new tests"; bun test --isolate $Y/unusualXmlSave.test.ts 2>&1 | tail -32
cat > $Y/zzProbe.ts <<'EOF_FILE'
/** Shared helpers of the review probes for PR 3644. Synthetic documents only. */
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

import { rezipPartsToArrayBuffer, toBytes } from '../docx/rezip/parts';
import { unzipContainer } from '../docx/wasm';
import { preloadEditWasm } from '../wasm/edit';
import { createYrsSession, saveYrsDocx, type YrsSession } from './index';

export const W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
export const R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const OFFICE = 'application/vnd.openxmlformats-officedocument.wordprocessingml';
export const NS = [
  `xmlns:w="${W}"`, `xmlns:r="${R}"`,
  'xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml"',
  'xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006"',
  'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"',
  'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"',
  'xmlns:wps="http://schemas.microsoft.com/office/word/2010/wordprocessingShape"',
  'xmlns:v="urn:schemas-microsoft-com:vml"', 'xmlns:x="urn:example"', 'mc:Ignorable="w14"',
].join(' ');

export interface Extra { header?: string; footnotes?: string; comments?: string; root?: string; sect?: string }

export function docx(body: string, extra: Extra = {}): Uint8Array {
  const parts: Record<string, string> = {};
  const rels: string[] = [];
  const types: string[] = [];
  const add = (name: string, kind: string, type: string, xml: string) => {
    parts[`word/${name}.xml`] = xml;
    rels.push(`<Relationship Id="rId${name}" Type="${R}/${kind}" Target="${name}.xml"/>`);
    types.push(`<Override PartName="/word/${name}.xml" ContentType="${OFFICE}.${type}+xml"/>`);
  };
  if (extra.header !== undefined) add('header1', 'header', 'header', `<w:hdr ${NS}>${extra.header}</w:hdr>`);
  if (extra.footnotes !== undefined) add('footnotes', 'footnotes', 'footnotes', `<w:footnotes ${NS}>${extra.footnotes}</w:footnotes>`);
  if (extra.comments !== undefined) add('comments', 'comments', 'comments', `<w:comments ${NS}>${extra.comments}</w:comments>`);
  const sect = extra.sect ?? (extra.header !== undefined ? '<w:sectPr><w:headerReference w:type="default" r:id="rIdheader1"/></w:sectPr>' : '<w:sectPr/>');
  const all = {
    '[Content_Types].xml': `<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="${OFFICE}.document.main+xml"/>${types.join('')}</Types>`,
    '_rels/.rels': `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="doc" Type="${R}/officeDocument" Target="word/document.xml"/></Relationships>`,
    ...(rels.length ? { 'word/_rels/document.xml.rels': `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">${rels.join('')}</Relationships>` } : {}),
    'word/document.xml': `<w:document ${extra.root ?? NS}><w:body>${body}${sect}</w:body></w:document>`,
    ...parts,
  };
  return new Uint8Array(rezipPartsToArrayBuffer(new Map(Object.entries(all).map(([name, xml]) => [name, toBytes(xml)]))));
}

export const partOf = (bytes: Uint8Array, name = 'word/document.xml') =>
  new TextDecoder().decode(unzipContainer(bytes)[name]);

export async function load(): Promise<void> {
  await preloadEditWasm(new Uint8Array(readFileSync(resolve(import.meta.dir, '../wasm/generated/edit/docx_edit_bg.wasm'))));
}

export const sessions: YrsSession[] = [];
export async function open(bytes: Uint8Array, clientId = 3): Promise<YrsSession> {
  const session = await createYrsSession({ clientId });
  sessions.push(session);
  session.openDocx(bytes, true);
  return session;
}

export function find(session: YrsSession, text: string): { story: string; paraId: string; text: string } {
  for (const story of session.storyIds()) {
    const found = session.paragraphs(story).find((candidate) => candidate.text.includes(text));
    if (found) return { story, paraId: found.paraId, text: found.text };
  }
  throw new Error(`no paragraph holds ${text}: ${JSON.stringify(texts(session))}`);
}

export const texts = (session: YrsSession) =>
  session.storyIds().sort().flatMap((story) => [`#${story.replace(/:[^:]*$/, '')}`, ...session.paragraphs(story).map(({ text }) => text)]);

export const save = (session: YrsSession) => saveYrsDocx(session, { updateModifiedDate: false, ...(process.env.ZZ_PROVENANCE ? { useLocalProvenance: true } : {}) } as never);

/** A strict well-formedness check: tags balanced, prefixes bound, attributes unique, one root. */
export function malformed(xml: string): string | undefined {
  const open: { name: string; mark: number }[] = [];
  const bound: string[] = ['xml', 'xmlns'];
  let at = 0;
  let roots = 0;
  const name = /[A-Za-z_][\w.\-]*(?::[A-Za-z_][\w.\-]*)?/y;
  while (at < xml.length) {
    const next = xml.indexOf('<', at);
    const text = xml.slice(at, next < 0 ? xml.length : next);
    if (/&(?!(#x[0-9a-fA-F]+|#[0-9]+|amp|lt|gt|quot|apos);)/.test(text)) return `stray ampersand at ${at}`;
    if (open.length === 0 && text.trim()) return `text outside the root at ${at}`;
    if (next < 0) break;
    at = next;
    const skip = (start: string, end: string) => {
      if (!xml.startsWith(start, at)) return false;
      const close = xml.indexOf(end, at + start.length);
      at = close < 0 ? Infinity : close + end.length;
      return true;
    };
    if (skip('<!--', '-->') || skip('<![CDATA[', ']]>') || skip('<?', '?>')) {
      if (at === Infinity) return 'unclosed aside';
      continue;
    }
    const end = xml[at + 1] === '/';
    name.lastIndex = at + (end ? 2 : 1);
    const tag = name.exec(xml)?.[0];
    if (!tag) return `bad tag at ${at}: ${xml.slice(at, at + 40)}`;
    let cursor = name.lastIndex;
    if (end) {
      const top = open.pop();
      if (top?.name !== tag) return `</${tag}> closes <${top?.name}> at ${at}`;
      bound.length = top.mark;
      while (/\s/.test(xml[cursor]!)) cursor += 1;
      if (xml[cursor] !== '>') return `bad end tag at ${at}`;
      at = cursor + 1;
      continue;
    }
    const mark = bound.length;
    const attributes: string[] = [];
    const attribute = /\s+([A-Za-z_][\w.\-]*(?::[A-Za-z_][\w.\-]*)?)\s*=\s*("[^"<]*"|'[^'<]*')/y;
    for (;;) {
      attribute.lastIndex = cursor;
      const found = attribute.exec(xml);
      if (!found) break;
      cursor = attribute.lastIndex;
      if (attributes.includes(found[1]!)) return `duplicate ${found[1]} at ${at}`;
      attributes.push(found[1]!);
      if (found[1]!.startsWith('xmlns:')) bound.push(found[1]!.slice(6));
    }
    while (/\s/.test(xml[cursor]!)) cursor += 1;
    for (const used of [tag, ...attributes]) {
      const prefix = used.includes(':') ? used.split(':')[0]! : undefined;
      if (prefix && !bound.includes(prefix)) return `unbound ${prefix} in <${tag}> at ${at}`;
    }
    if (open.length === 0) roots += 1;
    if (xml.startsWith('/>', cursor)) { bound.length = mark; at = cursor + 2; }
    else if (xml[cursor] === '>') { open.push({ name: tag, mark }); at = cursor + 1; }
    else return `bad start tag at ${at}: ${xml.slice(at, at + 60)}`;
  }
  if (open.length) return `unclosed <${open.at(-1)!.name}>`;
  return roots === 1 ? undefined : `${roots} roots`;
}

/** The `w:p` elements outside any other, asides skipped. */
export function spans(xml: string): string[] {
  const found: string[] = [];
  let depth = 0;
  let start = 0;
  for (const match of xml.matchAll(/<!--[\s\S]*?-->|<\?[\s\S]*?\?>|<!\[CDATA\[[\s\S]*?\]\]>|<(\/?)w:p(?=[\s/>])((?:[^>"']|"[^"]*"|'[^']*')*)>/g)) {
    if (match[1] === undefined) continue;
    const at = match.index!;
    if (match[1]) { depth -= 1; if (depth === 0) found.push(xml.slice(start, at + match[0].length)); }
    else if (match[2]!.trimEnd().endsWith('/')) { if (depth === 0) found.push(match[0]); }
    else { if (depth === 0) start = at; depth += 1; }
  }
  return found;
}

EOF_FILE
cat > $Y/zzNative.test.ts <<'EOF_FILE'
import { afterEach, beforeAll, it } from 'bun:test';
import type { YrsSession } from './index';
import { createYrsSession } from './index';
import { createEditSession, preloadProjectionWasm } from './projectionParity.support';
import { wrapSession } from './yrsSessionFacade';
import { docx, find, load, malformed, open, partOf, save, sessions, texts } from './zzProbe';

beforeAll(async () => { await load(); await preloadProjectionWasm(); }, 60_000);
afterEach(() => { for (const session of sessions.splice(0)) session.destroy(); });

const p = (value: string) => `<w:p><w:r><w:t>${value}</w:t></w:r></w:p>`;
const inner = (xml: string) => xml.slice(xml.indexOf('<w:body>') + 8, xml.indexOf('</w:body>'));
type Raw = ReturnType<typeof createEditSession> & { save_docx_native(): Uint8Array };

function native(name: string, body: string, change: (session: YrsSession) => void): void {
  const source = docx(body);
  const raw = createEditSession(48101) as Raw;
  const session = wrapSession(raw as never, 48101 as never) as YrsSession;
  session.openDocx(source, true);
  let result: string;
  try {
    change(session);
    const out = partOf(raw.save_docx_native());
    result = `saved ${malformed(out) ?? ''}\n  now ${inner(out)}`;
  } catch (error) { result = `refused: ${String(error).slice(0, 200)}`; }
  console.log(`=== native ${name}\n  was ${inner(partOf(source))}\n  ${result}`);
}
const type = (text: string) => (session: YrsSession) => {
  const { story, paraId } = find(session, text);
  session.insertText({ story, paraId, offset: 1 }, 'Q');
};

it('native save', () => {
  const holders: Record<string, string> = {
    comment: '<w:p><!-- keep me --><w:r><w:t>Spot</w:t></w:r></w:p>',
    instruction: '<w:p><?keep me?><w:r><w:t>Spot</w:t></w:r></w:p>',
    'comment in the text': '<w:p><w:r><w:t>Sp<!-- keep me -->ot</w:t></w:r></w:p>',
    'foreign element': '<w:p><x:mark/><w:r><w:t>Spot</w:t></w:r></w:p>',
    'foreign element in the run': '<w:p><w:r><w:t>Spot</w:t><x:mark>data</x:mark></w:r></w:p>',
    'foreign element in rPr': '<w:p><w:r><w:rPr><x:mark/></w:rPr><w:t>Spot</w:t></w:r></w:p>',
    'unprefixed attribute': '<w:p kind="a"><w:r><w:t>Spot</w:t></w:r></w:p>',
    'outer space': '<w:p><w:r><w:t>Spot </w:t></w:r></w:p>',
    'CDATA after the text': '<w:p><w:r><w:t>Spot</w:t></w:r><w:r><w:t><![CDATA[data]]></w:t></w:r></w:p>',
  };
  for (const [name, holder] of Object.entries(holders)) {
    native(`${name}, holder typed`, `${p('First')}${holder}`, type('Spot'));
    native(`${name}, other typed`, `${p('First')}${holder}`, type('First'));
  }
  native('comment between, split beside', `${p('First')}<!-- c -->${p('Second')}`, (session) => {
    const { story, paraId } = find(session, 'First');
    session.splitParagraph({ story, paraId, offset: 2 });
  });
  native('unprefixed br page in another', `${p('First')}<w:p><w:r><w:br type="page"/><w:t>Brk</w:t></w:r></w:p>`, type('First'));
});

it('timing', async () => {
  for (const size of [500, 1000, 2000, 4000]) {
    for (const [name, spots] of [['with spots', '<!---->'.repeat(size)], ['without', '']] as const) {
      const box = `<w:r><w:pict><v:rect><v:textbox><w:txbxContent>${'<w:p/>'.repeat(size)}</w:txbxContent></v:textbox></v:rect></w:pict></w:r>`;
      const bytes = docx(`${p('First')}<w:p>${box}${spots}</w:p>`);
      let start = performance.now();
      const session = await open(bytes);
      const opened = performance.now() - start;
      type('First')(session);
      start = performance.now();
      await save(session);
      console.log(`TIME ${size} paragraphs ${name}: file ${bytes.length} bytes, open ${opened.toFixed(0)} ms, save ${(performance.now() - start).toFixed(0)} ms`);
    }
  }
}, 3_600_000);

it('two sessions', async () => {
  const body = `${p('First')}<!-- between --><w:p kind="a"><!-- in --><w:r><w:t>Spot</w:t></w:r></w:p>${p('Middle')}<w:p><w:r><w:rPr><w:b/><w:fitText w:val="900" w:id="1"/></w:rPr><w:t>Fragile</w:t></w:r></w:p>`;
  const pairs: [string, (s: YrsSession) => void, (s: YrsSession) => void][] = [
    ['typing in both, one in the holder', type('First'), type('Spot')],
    ['typing beside and split elsewhere', type('First'), (s) => { const at = find(s, 'Middle'); s.splitParagraph({ story: at.story, paraId: at.paraId, offset: 2 }); }],
    ['typing in the holder and split beside the spot', type('Spot'), (s) => { const at = find(s, 'First'); s.splitParagraph({ story: at.story, paraId: at.paraId, offset: 2 }); }],
  ];
  for (const withBytes of [true, false]) for (const [name, one, two] of pairs) {
    const source = await open(docx(body), 91030);
    const peer = await createYrsSession({ clientId: 91031 });
    sessions.push(peer);
    if (withBytes) peer.openDocx(docx(body), false);
    peer.loadState(source.encodeState());
    one(source); two(peer);
    source.applyUpdate(peer.encodeStateAsUpdate(source.encodeStateVector()));
    peer.applyUpdate(source.encodeStateAsUpdate(peer.encodeStateVector()));
    const outs: string[] = [];
    for (const session of [source, peer]) {
      try { outs.push(partOf((await save(session)).bytes)); } catch (error) { outs.push(`refused ${String(error).slice(0, 160)}`); }
    }
    console.log(`PEERS ${name}, peer with bytes ${withBytes}: same file ${outs[0] === outs[1]}, texts equal ${texts(source).join() === texts(peer).join()}\n  source ${outs[0]!.includes('<w:body>') ? inner(outs[0]!) : outs[0]}\n  peer   ${outs[1]!.includes('<w:body>') ? inner(outs[1]!) : outs[1]}`);
  }
});

EOF_FILE
cat > $Y/zzLimits.test.ts <<'EOF_FILE'
import { afterEach, beforeAll, it } from 'bun:test';
import { docx, find, load, open, partOf, save, sessions } from './zzProbe';
beforeAll(load, 60_000);
afterEach(() => { for (const session of sessions.splice(0)) session.destroy(); });
const inner = (xml: string) => xml.slice(xml.indexOf('<w:body>') + 8, xml.indexOf('</w:body>'));
const F = '<w:p><w:r><w:t>First</w:t></w:r></w:p>';
const PB = '<w:p><w:r><w:br w:type="page"/></w:r></w:p>';
const cases: [string, string, string, 'type' | 'delete'][] = [
  ['comment in text before a range', `${F}<w:p><w:r><w:t>Ab<!-- note -->cd</w:t></w:r><w:commentRangeStart w:id="1"/><w:r><w:t>ef</w:t></w:r><w:commentRangeEnd w:id="1"/><w:r><w:commentReference w:id="1"/></w:r></w:p>`, 'First', 'type'],
  ['x:ins', `${F}<w:p><x:ins w:id="5" w:author="A"><w:r><w:t>ins</w:t></w:r></x:ins></w:p>`, 'First', 'type'],
  ['break in edited, kind', `<w:p kind="a"><w:r><w:t>T0x</w:t></w:r><w:r><w:br w:type="page"/></w:r></w:p>${PB}`, 'T0x', 'delete'],
  ['break in edited, plain', `<w:p><w:r><w:t>T0x</w:t></w:r><w:r><w:br w:type="page"/></w:r></w:p>${PB}`, 'T0x', 'delete'],
  ['break in edited, kind, typed, text next', `<w:p kind="a"><w:r><w:t>T0x</w:t></w:r><w:r><w:br w:type="page"/></w:r></w:p>${F}`, 'T0x', 'type'],
];
it('limits', async () => {
  for (const [name, body, text, how] of cases) {
    const comments = '<w:comment w:id="1" w:author="A"><w:p><w:r><w:t>n</w:t></w:r></w:p></w:comment>';
    const session = await open(docx(body, { comments }));
    const { story, paraId } = find(session, text);
    if (how === 'type') session.insertText({ story, paraId, offset: 1 }, 'Q');
    else (session as any).deleteRange({ story, start: { paraId, offset: 1 }, end: { paraId, offset: 3 } });
    console.log(`LIMIT ${name}\n was ${inner(body.length ? partOf(docx(body)) : '')}\n now ${inner(partOf((await save(session)).bytes))}`);
  }
});

EOF_FILE
cat > $Y/zzEdge.test.ts <<'EOF_FILE'
import { afterEach, beforeAll, it } from 'bun:test';
import type { YrsSession } from './index';
import { docx, find, load, open, partOf, save, sessions } from './zzProbe';
beforeAll(load, 60_000);
afterEach(() => { for (const session of sessions.splice(0)) session.destroy(); });
const FRAGILE = '<w:p><w:r><w:rPr><w:b/><w:fitText w:val="900" w:id="1"/></w:rPr><w:t>Fragile</w:t></w:r></w:p>';
const inner = (xml: string) => xml.slice(xml.indexOf('<w:body>') + 8, xml.indexOf('</w:body>'));
const del = (text: string, from: number, to: number) => (session: YrsSession) => {
  const { story, paraId } = find(session, text);
  session.deleteRange({ story, start: { paraId, offset: from }, end: { paraId, offset: to } });
};
const type = (text: string, offset = 1) => (session: YrsSession) => { const { story, paraId } = find(session, text); session.insertText({ story, paraId, offset }, 'Q'); };
const FIELD = '<w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r><w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>2</w:t></w:r><w:r><w:fldChar w:fldCharType="end"/></w:r>';
const BOX = '<w:r><mc:AlternateContent><mc:Choice Requires="wps"><w:drawing><wp:inline><wp:extent cx="914400" cy="457200"/><wp:docPr id="7" name="Box"/><a:graphic><a:graphicData uri="http://schemas.microsoft.com/office/word/2010/wordprocessingShape"><wps:wsp><wps:spPr/><wps:txbx><w:txbxContent><w:p><w:r><w:t>Boxed</w:t></w:r></w:p></w:txbxContent></wps:txbx><wps:bodyPr/></wps:wsp></a:graphicData></a:graphic></wp:inline></w:drawing></mc:Choice></mc:AlternateContent></w:r>';
const CASES: [string, string, (session: YrsSession) => void][] = [
  ['bookmark deleted', 'S<w:r><w:t>Spot</w:t></w:r><w:bookmarkStart w:id="1" w:name="b"/><w:r><w:t>mark</w:t></w:r><w:bookmarkEnd w:id="1"/><w:r><w:t>tail</w:t></w:r>', del('Spot', 3, 10)],
  ['typed beside a bookmark', 'S<w:r><w:t>Spot</w:t></w:r><w:bookmarkStart w:id="1" w:name="b"/><w:r><w:t>mark</w:t></w:r><w:bookmarkEnd w:id="1"/><w:r><w:t>tail</w:t></w:r>', type('Spot')],
  ['field deleted', `S<w:r><w:t>Spot</w:t></w:r>${FIELD}<w:r><w:t>tail</w:t></w:r>`, del('Spot', 3, 7)],
  ['typed beside a field', `S<w:r><w:t>Spot</w:t></w:r>${FIELD}<w:r><w:t>tail</w:t></w:r>`, type('Spot')],
  ['typed before a last page break', 'S<w:r><w:t>Spot</w:t></w:r><w:r><w:br w:type="page"/></w:r>', type('Spot')],
  ['text deleted before a last page break', 'S<w:r><w:t>Spot</w:t></w:r><w:r><w:br w:type="page"/></w:r>', del('Spot', 1, 4)],
  ['typed, text box and last page break', `S<w:r><w:t>Spot</w:t></w:r>${BOX}<w:r><w:br w:type="page"/></w:r>`, type('Spot')],
  ['typed, last page break and text box', `S<w:r><w:t>Spot</w:t></w:r><w:r><w:br w:type="page"/></w:r>${BOX}`, type('Spot')],
];
it('edge', async () => {
  for (const [name, content, change] of CASES) for (const spot of ['<!-- c -->', '']) {
    const session = await open(docx(`<w:p><w:r><w:t>First</w:t></w:r></w:p><w:p>${content.replace('S', spot)}</w:p><w:p><w:r><w:t>Next</w:t></w:r></w:p>${FRAGILE}`));
    try { change(session); const out = inner(partOf((await save(session)).bytes));
      console.log(`EDGE ${name}, ${spot ? 'with a comment' : 'without'}: unedited paragraph kept ${out.includes(FRAGILE)}\n  now ${out}`);
    } catch (error) { console.log(`EDGE ${name}, ${spot || 'without'}: ${String(error).slice(0, 200)}`); }
  }
  const source = docx(`<w:p><w:r><w:t>First</w:t></w:r></w:p><w:p><w:r><w:br type="page"/><w:t>Brk</w:t></w:r></w:p>${FRAGILE}`);
  let bytes = source;
  for (let round = 1; round <= 3; round += 1) {
    const session = await open(bytes);
    type(round === 1 ? 'First' : 'Q')(session);
    bytes = (await save(session)).bytes;
    console.log(`BREAK round ${round}: ${inner(partOf(bytes))}`);
  }
  const again = await open(bytes);
  type('Brk', 1)(again);
  console.log(`BREAK then typed in the paragraph itself: ${inner(partOf((await save(again)).bytes))}`);
});

EOF_FILE
cat > $Y/zz3557.test.ts <<'EOF_FILE'
import { afterEach, beforeAll, describe, expect, test } from 'bun:test';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { rezipPartsToArrayBuffer, toBytes } from '../docx/rezip/parts';
import { preloadEditWasm } from '../wasm/edit';
import { preloadOpcWasm, unzipContainer } from '../wasm/opc';
import { createYrsSession, saveYrsDocx, type YrsSession } from './index';

const W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const W14 = 'http://schemas.microsoft.com/office/word/2010/wordml';
const R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const sessions: YrsSession[] = [];

beforeAll(async () => {
  await preloadEditWasm(new Uint8Array(readFileSync(resolve(import.meta.dir, '../wasm/generated/edit/docx_edit_bg.wasm'))));
  await preloadOpcWasm(new Uint8Array(readFileSync(resolve(import.meta.dir, '../wasm/generated/opc/ooxml_opc_bg.wasm'))));
}, 30_000);
afterEach(() => {
  for (const session of sessions.splice(0)) session.destroy();
});

const run = (content: string) => `<w:r>${content}</w:r>`;
const text = (value: string) => run(`<w:t xml:space="preserve">${value}</w:t>`);
const code = (value: string) => run(`<w:instrText xml:space="preserve"> ${value} </w:instrText>`);
const mark = (kind: string) => run(`<w:fldChar w:fldCharType="${kind}"/>`);
const begin = (lineBreak: string) =>
  run(`<w:fldChar w:fldCharType="begin"><w:fldData xml:space="preserve">QUFB${lineBreak}QkJC${lineBreak}</w:fldData></w:fldChar>`);

/** A plain paragraph, then one with a field whose code holds a nested field, both with field data. */
function documentXml(lineBreak: string): string {
  const field = begin(lineBreak) + code('ADDIN OUTER') + begin(lineBreak) + code('ADDIN INNER') + mark('end') +
    mark('separate') + text('(1)') + mark('end');
  return `<w:document xmlns:w="${W}" xmlns:w14="${W14}"><w:body>` +
    `<w:p w14:paraId="0000001A">${text('Plain text')}</w:p>` +
    `<w:p w14:paraId="0000001B">${text('Cited')}${text(' text ')}${field}${text('.')}</w:p>` +
    '<w:sectPr/></w:body></w:document>';
}

function docx(xml: string): Uint8Array {
  const parts = new Map<string, Uint8Array>();
  const add = (name: string, content: string) => parts.set(name, toBytes(content));
  add('[Content_Types].xml', '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>');
  add('_rels/.rels', `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="doc" Type="${R}/officeDocument" Target="word/document.xml"/></Relationships>`);
  add('word/document.xml', xml);
  return new Uint8Array(rezipPartsToArrayBuffer(parts));
}

async function saved(xml: string, edit?: { paraId: string; offset: number; text: string }) {
  const session = await createYrsSession();
  sessions.push(session);
  session.openDocx(docx(xml), true);
  if (edit) session.insertText({ story: 'body', paraId: edit.paraId, offset: edit.offset }, edit.text);
  const result = await saveYrsDocx(session, { updateModifiedDate: false });
  return {
    xml: new TextDecoder().decode(unzipContainer(result.bytes)['word/document.xml']),
    structureDropped: result.structureDropped,
  };
}

describe.each([
  ['CRLF', '\r\n'],
  ['CR', '\r'],
  ['LF', '\n'],
  ['a referenced carriage return', '&#13;\n'],
  ['a hexadecimal reference', '&#xD;\n'],
])('w:fldData with %s line breaks', (_name, lineBreak) => {
  const source = documentXml(lineBreak);

  test('is kept without an edit', async () => {
    expect((await saved(source)).xml).toBe(source);
  });

  test('is kept when another paragraph is edited', async () => {
    const result = await saved(source, { paraId: '0000001A', offset: 5, text: 'X' });
    expect(result.xml).toBe(source.replace('Plain text', 'PlainX text'));
    expect(result.structureDropped).toBeUndefined();
  });

  test('is kept when its own paragraph is edited', async () => {
    const result = await saved(source, { paraId: '0000001B', offset: 2, text: 'X' });
    expect(result.xml).toBe(source.replace('Cited', 'CiXted'));
    expect(result.structureDropped).toBeUndefined();
  });
});

test('a save that writes the whole body names the w:fldData it loses', async () => {
  const source = documentXml('\n').replace('<w:sectPr/>', '<!-- note --><w:sectPr/>');
  const result = await saved(source, { paraId: '0000001A', offset: 5, text: 'X' });
  expect(result.xml).not.toContain('<w:fldData');
  expect(result.structureDropped?.map(({ part, dropped, paragraphs }) =>
    ({ part, dropped, paragraphs: paragraphs.map(({ paraId, dropped }) => ({ paraId, dropped })) }))).toEqual([
    { part: 'word/document.xml', dropped: ['w:fldData'], paragraphs: [{ paraId: '0000001B', dropped: ['w:fldData'] }] },
  ]);
});
test('double hyphen: a save that writes the whole body names the w:fldData it loses', async () => {
  const source = documentXml('\n').replace('<w:sectPr/>', '<!-- a--b --><w:sectPr/>');
  const result = await saved(source, { paraId: '0000001A', offset: 5, text: 'X' });
  expect(result.xml).not.toContain('<w:fldData');
  expect(result.structureDropped?.map(({ part, dropped, paragraphs }) =>
    ({ part, dropped, paragraphs: paragraphs.map(({ paraId, dropped }) => ({ paraId, dropped })) }))).toEqual([
    { part: 'word/document.xml', dropped: ['w:fldData'], paragraphs: [{ paraId: '0000001B', dropped: ['w:fldData'] }] },
  ]);
});

EOF_FILE
for f in zzNative zzLimits zzEdge zz3557; do echo "== $f"; bun test $Y/$f.test.ts 2>&1; done
rm $Y/zz*
echo "== without the fixes"
cat > /tmp/mutate.py <<'EOF_FILE'
# puts the PR head's behaviour back in the copy under test, new tests stay
def sub(p,a,b,n=1):
    s=open(p).read(); assert s.count(a)==n,(p,a,s.count(a)); open(p,'w').write(s.replace(a,b))
sub('crates/docx-parse/src/serializer/splice.rs','.or_else(|| attribute(tag, "type"))','')
p='crates/docx-parse/src/paragraph_identity.rs'
s=open(p).read(); a=s.index('        // Indices into `paragraphs`'); b=s.index('        Some(found)\n    }\n\n    pub fn is_empty')
old='''        for spot in spots {
            let next = paragraphs.partition_point(|(span, _)| span.start <= spot);
            let before = next.checked_sub(1).map(|at| &paragraphs[at]);
            if let Some((_, ordinals)) = before.filter(|(span, _)| span.contains(&spot)) {
                found.inside.extend(ordinals.clone());
            } else {
                found.outside = true;
                for (_, ordinals) in before.into_iter().chain(paragraphs.get(next)) {
                    found.beside.extend(ordinals.clone());
                }
            }
        }
'''
open(p,'w').write(s[:a]+old+s[b:])
sub('crates/docx-edit/src/save/session.rs','UnusualSpots::find(original).unwrap_or_default()','UnusualSpots::default()')

EOF_FILE
python3 /tmp/mutate.py && git diff --stat && bun run build:docx-wasm > /tmp/w2.log 2>&1; echo "wasm $?"
bun test --isolate $Y/unusualXmlSave.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)'
cargo test --locked -p betteroffice-docx-edit --test session_save refuses_to_drop 2>&1 | grep -E '^test |^test result' | cut -c1-200
exit 0
