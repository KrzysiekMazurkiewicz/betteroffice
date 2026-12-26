#!/bin/bash
export CARGO_PROFILE_DEV_DEBUG=0 CARGO_PROFILE_TEST_DEBUG=0
OLD=54729dacadb5641243d7b79951969e9890b1ec71
D=packages/docx-react/src/components/DocxEditor
T="$D/hooks/useTableDialogs.test.tsx $D/peerless/shellController.test.ts packages/docx/src/yrs/residentCommandTables.test.ts"
cat > crates/betteroffice-docx/tests/zz_bad_color.rs <<'R'
#![cfg(all(feature = "raster", feature = "pdf"))]
use betteroffice_docx::{Document, OpenOptions, PdfOptions, PngTarget, RenderOptions};
#[test]
fn bad_color() {
    let ns = r#"xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main""#;
    for side in ["top", "tl2br", "tr2bl"] {
        let body = format!(r#"<w:tbl><w:tblPr/><w:tblGrid><w:gridCol w:w="1700"/></w:tblGrid><w:tr><w:tc><w:tcPr><w:tcW w:w="1700" w:type="dxa"/><w:tcBorders><w:{side} w:val="single" w:sz="8" w:space="0" w:color="zz"/></w:tcBorders></w:tcPr><w:p><w:r><w:t>x</w:t></w:r></w:p></w:tc></w:tr></w:tbl><w:p/>"#);
        let parts: Vec<(String, Vec<u8>)> = vec![
            ("[Content_Types].xml".into(), br#"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>"#.to_vec()),
            ("_rels/.rels".into(), br#"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>"#.to_vec()),
            ("word/document.xml".into(), format!(r#"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document {ns}><w:body>{body}<w:sectPr/></w:body></w:document>"#).into_bytes()),
        ];
        let options = OpenOptions { font_source: betteroffice_docx::fonts::FontSource::Backstop, ..OpenOptions::default() };
        let doc = Document::open_with_options(&ooxml_opc::rezip_parts(&parts).unwrap(), &options).unwrap();
        let png = doc.render_png(PngTarget { page: 0 }, &RenderOptions::default()).map(|_| "ok").map_err(|e| e.to_string());
        let pdf = doc.export_pdf(&PdfOptions::default()).map(|_| "ok").map_err(|e| e.to_string());
        println!("EXPORT {side}: png {png:?} pdf {pdf:?}");
    }
}
R
rust() {
  cargo test --locked -p betteroffice-docx-edit --test cell_border_conflicts 2>&1 | grep -E "^test |^error|left:|right:"
  cargo test --locked -p betteroffice-docx --features pdf --test zz_bad_color -- --nocapture 2>&1 | grep -E "EXPORT|^error|^test "
}
ts() { bun test --isolate --timeout 60000 $T 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)|Received|^error" | cut -c1-300; }
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm > /tmp/wasm.log 2>&1; echo "wasm $?"
echo "=== WITH FIX"; ts; rust
git checkout $OLD -- crates/docx-edit/src $D/hooks/useTableDialogs.ts $D/peerless/shellController.ts
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm > /tmp/wasm2.log 2>&1; echo "wasm old $?"
echo "=== WITHOUT FIX"; ts; rust
