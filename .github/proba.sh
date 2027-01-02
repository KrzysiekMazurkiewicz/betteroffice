export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never NODE_OPTIONS=--max-old-space-size=8192
bun run build:wasm --parity > /tmp/w.txt 2>&1 || tail -30 /tmp/w.txt
bun run build:docx-wasm --parity > /tmp/w2.txt 2>&1 || tail -30 /tmp/w2.txt
bun scripts/check-changeset-length.ts | tail -3
for p in docx-react; do (cd packages/$p && bun x tsc --noEmit 2>&1 | head -30); done
echo "== tests"; bun test --isolate packages/docx-i18n shared/i18n-glossary scripts/hardcoded-ui-strings.test.ts packages/docx-react/src/components/ui packages/docx-react/src/components/toolbar packages/docx-react/src/commands 2>&1 | grep -aE '^\(fail\)|^ *[0-9]+ (pass|fail)|^error|Expected|Received|^[-+] ' | head -60
echo "== build"
( (cd packages/docx && bunx tsup && bun scripts/copy-assets.ts); (cd packages/xlsx && bunx tsup); (cd packages/pptx && bunx tsup)
for f in docx xlsx pptx; do bun run --filter "@betteroffice/$f-i18n" build; bun run --filter "@betteroffice/$f-react" build; done
bun run --filter @betteroffice/desktop build; (cd packages/vsdx && bunx tsup) ) > /tmp/b.txt 2>&1; tail -5 /tmp/b.txt | cut -c1-300
bun x tsc -p e2e/tsconfig.json 2>&1 | head -20
bunx playwright install chromium > /tmp/pi.txt 2>&1 || tail -5 /tmp/pi.txt
cat > e2e/browser/zz-shot.browser.ts <<'T'
import { test } from 'playwright/test';
import JSZip from 'jszip';
test.use({ viewport: { width: 1500, height: 900 }, deviceScaleFactor: 1 });
test('shot', async ({ page }) => {
  const zip = new JSZip();
  zip.file('[Content_Types].xml', '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>');
  zip.file('_rels/.rels', '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rIdDoc" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>');
  const b = (s: string) => `<w:${s} w:val="single" w:sz="4" w:space="0" w:color="000000"/>`;
  const c = (t: string, w: number, d = '') => `<w:tc><w:tcPr><w:tcW w:w="${w}" w:type="dxa"/>${d}</w:tcPr><w:p><w:r><w:t>${t}</w:t></w:r></w:p></w:tc>`;
  const up = '<w:textDirection w:val="btLr"/>';
  zip.file('word/document.xml', '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body><w:p><w:r><w:t>Deliveries</w:t></w:r></w:p>' +
    `<w:tbl><w:tblPr><w:tblW w:w="4200" w:type="dxa"/><w:tblBorders>${['top', 'left', 'bottom', 'right', 'insideH', 'insideV'].map(b).join('')}</w:tblBorders></w:tblPr><w:tblGrid>${'<w:gridCol w:w="1400"/>'.repeat(3)}</w:tblGrid>` +
    `<w:tr><w:trPr><w:trHeight w:val="1400"/></w:trPr>${c('January', 1400)}${c('February', 1400)}${c('March', 1400)}</w:tr><w:tr>${c('12', 1400)}${c('15', 1400)}${c('9', 1400)}</w:tr></w:tbl><w:p/>` +
    '<w:sectPr><w:pgSz w:w="12240" w:h="15840"/><w:pgMar w:top="1440" w:bottom="1440" w:left="1440" w:right="1440"/></w:sectPr></w:body></w:document>');
  await page.goto('/?format=docx&peerless=1');
  await page.locator('input[type=file]').last().setInputFiles({ name: 'deliveries.docx', mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', buffer: await zip.generateAsync({ type: 'nodebuffer' }) });
  await page.locator('canvas[data-page-index]').first().waitFor({ timeout: 60000 });
  const input = page.locator('.paged-editor__input');
  await input.focus(); await input.press('ControlOrMeta+Home'); await input.press('ArrowDown');
  await page.waitForTimeout(1500);
  const pick = async (label: string, click: boolean) => {
    const more = page.getByTestId('toolbar-table-more');
    if (await more.isVisible()) { await more.click(); const b = page.getByRole('button', { name: label, exact: true }); await b.scrollIntoViewIfNeeded(); await b.hover(); if (click) await b.click(); }
    else { await page.getByTestId('toolbar-more').click(); let m = page.getByRole('menu', { name: 'More actions', exact: true });
      for (const l of ['Table', 'Text direction']) { await m.locator(`[data-label="${l}"]`).focus(); await page.keyboard.press('ArrowRight'); m = page.getByRole('menu', { name: l, exact: true }); await m.waitFor(); }
      if (click) await m.locator(`[data-label="${label}"]`).click(); }
  };
  await pick('Bottom to top', true);
  await page.waitForTimeout(1000);
  await pick('Top to bottom', false);
  await page.waitForTimeout(500);
  await page.screenshot({ path: '/tmp/shot1.png' });
});
T
bunx playwright test --config e2e/browser/playwright.config.ts docx-worker-table-formatting zz-shot 2>&1 | grep -v "^$" | tail -70 | cut -c1-300
for f in /tmp/shot*.png; do python3 -c "
from PIL import Image" 2>/dev/null; echo "PNG $f"; base64 -w 4000 $f; echo ENDPNG; done
exit 0
