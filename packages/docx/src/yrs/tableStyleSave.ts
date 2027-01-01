import type { BlockContent, Document } from '../types/document';
import { escapeXml } from './listDefinitionSave';
import { builtinTableStyles, isBuiltinTableStyle } from './tableStyleOptions';

/** The styles tables were given in the editor; one the source already named keeps its cascade record. */
function chosenTableStyles(node: unknown, chosen: Set<string>, seen: Set<object>): void {
  if (node === null || typeof node !== 'object' || ArrayBuffer.isView(node) || node instanceof ArrayBuffer || seen.has(node)) return;
  seen.add(node);
  if ('type' in node && node.type === 'table' && 'formatting' in node) {
    const formatting = node.formatting as { styleId?: string; styleCascade?: unknown } | undefined;
    if (formatting?.styleId && !formatting.styleCascade) chosen.add(formatting.styleId);
  }
  for (const entry of node instanceof Map ? node.values() : Object.values(node)) chosenTableStyles(entry, chosen, seen);
}

const CELL_MARGINS = /<w:tblCellMar>.*?<\/w:tblCellMar>/s;

/**
 * The definitions `styles.xml` of `document` lacks for the built-in table styles that tables in
 * `stories` were given, based on the document's Normal Table, else with the cell margins of Word's.
 * @internal
 */
export function missingTableStyles(document: Document, stories: BlockContent[][]): Array<[styleId: string, xml: string]> {
  const styles = document.package.styles?.styles;
  if (!styles) return [];
  const chosen = new Set<string>();
  chosenTableStyles(stories, chosen, new Set());
  for (const style of styles) chosen.delete(style.styleId);
  if (!chosen.size) return [];
  const base = styles.find((style) => style.type === 'table' && style.default && style.name === 'Normal Table')?.styleId;
  return builtinTableStyles().flatMap(({ style, xml }) => {
    const definition = base ? xml.replace(/<w:basedOn w:val="[^"]*"\/>/, () => `<w:basedOn w:val="${escapeXml(base)}"/>`).replace(CELL_MARGINS, '')
      : xml.replace(/<w:basedOn w:val="[^"]*"\/>/, '');
    return [...chosen].filter((id) => isBuiltinTableStyle(id, style.styleId)).map((id): [string, string] =>
      [id, definition.replace(`w:styleId="${style.styleId}"`, `w:styleId="${id}"`)]);
  });
}

/** `styles.xml` with the `w:style` element `definition` added, unchanged when it already defines a style of that id. @internal */
export function withStyle(styles: string, styleId: string, definition: string): string {
  const root = styles.match(/<(?:([\w.-]+):)?styles\b[^>]*>/);
  if (!root) throw new Error('The styles part has no root element');
  const prefix = root[1];
  if (new RegExp(`\\s${prefix ?? '[\\w.-]+'}:styleId=(["'])${styleId}\\1`).test(styles)) return styles;
  const namespace = prefix ? undefined : root[0].match(/\sxmlns=(["'])(.*?)\1/)?.[2];
  const style = prefix ? definition.replace(/(<\/?|\s)w:/g, `$1${prefix}:`)
    : definition.replace('<w:style ', `<w:style xmlns:w="${namespace}" `);
  const name = prefix ? `${prefix}:styles` : 'styles';
  if (root[0].endsWith('/>')) return styles.replace(root[0], () => `${root[0].slice(0, -2)}>${style}</${name}>`);
  const close = styles.lastIndexOf(`</${name}`);
  return styles.slice(0, close) + style + styles.slice(close);
}
