set -u
NEW=$(git log --format=%H --grep='refuse an edit batch that would drop' -1); OLD=d8e4a085ccb6c045517d28a0a6722c3529e4d983; MAIN=93bd52f3b01ec65b53c4a8af0cb2851b925aadfa
f() { grep -E '^test .*(FAILED|ok)$|^test result|^error|panicked|^FACADE|^  now' | cut -c1-260; }
cat > crates/betteroffice-docx/tests/zz_facade.rs <<'RS'
//! Review probe: does the facade's session save refuse to drop what a paragraph with unusual XML holds?
mod common;

use betteroffice_docx::{Document, EditRequest};
use common::{parts_of, sample_docx, with_document_xml};
use serde_json::{Value, json};

const ALPHA: &str = r#"<w:p w14:paraId="1A000001"><w:r><w:t>Alpha</w:t></w:r></w:p>"#;
const TAIL: &str = r#"<w:p w14:paraId="1A000003"><w:r><w:rPr><w:b/><w:fitText w:val="900" w:id="1"/></w:rPr><w:t>Fragile</w:t></w:r></w:p>"#;

fn package(body: &str) -> Vec<u8> {
    with_document_xml(&sample_docx(), |mut xml| {
        let start = xml.find("<w:body>").unwrap() + "<w:body>".len();
        let end = xml.rfind("<w:sectPr>").unwrap();
        xml.replace_range(start..end, body);
        xml
    })
}

fn body(bytes: &[u8]) -> String {
    let xml = parts_of(bytes)
        .into_iter()
        .find_map(|(name, bytes)| (name == "word/document.xml").then_some(bytes))
        .map(|bytes| String::from_utf8(bytes).unwrap())
        .unwrap();
    let start = xml.find("<w:body>").unwrap() + "<w:body>".len();
    xml[start..xml.rfind("<w:sectPr>").unwrap()].to_owned()
}

fn step(kind: &str, para_id: &str) -> Value {
    match kind {
        "typed" => json!({ "op": "insertText", "target": { "kind": "paragraph", "story": "body", "paraId": para_id }, "at": "end", "text": "Q" }),
        "replaced" => json!({ "op": "replaceText", "target": { "kind": "paragraph", "story": "body", "paraId": para_id }, "text": "New" }),
        _ => json!({ "op": "deleteParagraphs", "story": "body", "firstParaId": para_id, "lastParaId": para_id }),
    }
}

#[test]
fn facade() {
    for (name, content) in [
        ("comment", "<!-- note --><w:r><w:t>Spot</w:t></w:r>"),
        ("instruction", "<?note text?><w:r><w:t>Spot</w:t></w:r>"),
        ("cdata", "<w:r><w:t>Spot</w:t></w:r><w:r><w:t><![CDATA[data]]></w:t></w:r>"),
        ("foreign", r#"<w:r><w:t>Spot</w:t><x:mark xmlns:x="urn:x">data</x:mark></w:r>"#),
        ("still refused comment", "<!-- a--b --><w:r><w:t>Spot</w:t></w:r>"),
        ("plain", "<w:r><w:t>Spot</w:t></w:r>"),
    ] {
        let holder = format!(r#"<w:p w14:paraId="1A000002">{content}</w:p>"#);
        let source = package(&format!("{ALPHA}{holder}{TAIL}"));
        for joined in [false, true] {
            for (kind, para_id) in [("typed", "1A000002"), ("replaced", "1A000002"), ("deleted", "1A000002"), ("typed", "1A000001")] {
                let mut document = if joined {
                    Document::open_collaborative(&source, 42).unwrap()
                } else {
                    Document::open(&source).unwrap()
                };
                let batch = json!({ "expectVersion": document.version().as_str(), "steps": [step(kind, para_id)] });
                let request = EditRequest::from_json(&batch.to_string()).unwrap().unwrap();
                let label = format!("FACADE {name}, joined {joined}, {kind} {para_id}");
                match document.apply_edits(&request) {
                    Ok(Ok(applied)) => {
                        let report = document.save_report().map(|report| format!("{:?}", report.structure_dropped));
                        println!("{label}: applied {}, report {report:?}\n  now {}", applied.applied, document.save().map_or_else(|error| format!("SAVE {error}"), |bytes| body(&bytes).replace(TAIL, "F").replace(ALPHA, "A")));
                    }
                    Ok(Err(refusal)) => println!("{label}: refused {refusal:?}"),
                    Err(error) => println!("{label}: error {error}"),
                }
            }
        }
    }
}
RS
T="cargo test --locked -p betteroffice-docx"
echo "RESULT == new"; $T --test edit_batches unusual_xml 2>&1 | f; $T --test zz_facade -- --nocapture 2>&1 | f
echo "RESULT == previous head"; git checkout $OLD -- crates/betteroffice-docx/src crates/docx-edit/src crates/docx-parse/src; $T --test edit_batches unusual_xml 2>&1 | f
echo "RESULT == main"; git checkout $MAIN -- crates/betteroffice-docx/src crates/docx-edit/src crates/docx-parse/src; $T --test zz_facade -- --nocapture 2>&1 | f
git checkout $NEW -- crates; rm crates/betteroffice-docx/tests/zz_facade.rs; $T 2>&1 | grep -E 'FAILED|test result|^error' | sort | uniq -c
cargo test --locked -p betteroffice-agents 2>&1 | grep -E 'FAILED|test result|^error' | sort | uniq -c
cargo clippy --locked --all-targets -p betteroffice-docx -p betteroffice-docx-parse -p betteroffice-docx-edit -- -D warnings 2>&1 | grep -E '^(error|warning)|Finished' ; cargo fmt --all --check; echo "RESULT fmt $?"
