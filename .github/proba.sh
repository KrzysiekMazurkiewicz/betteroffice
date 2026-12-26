set -u; export CARGO_TERM_COLOR=never
F=crates/docx-layout/src/measure_blocks.rs; M=crates/docx-layout/src; HEAD0=$(git rev-parse HEAD); mkdir -p /tmp/p
cat > /tmp/p/c.rs <<'EOC'
// appended to crates/docx-layout/src/measure_blocks.rs as `#[cfg(test)] mod probe3607`
use super::*;
use serde_json::{Value, json};

fn config() -> MeasurementConfig {
    let font = crate::register_measure_font(include_bytes!(
        "../../ooxml-text/tests/fonts/LiberationSans-Regular.ttf"
    ))
    .unwrap();
    MeasurementConfig {
        font_chains: BTreeMap::from([("arial|0|0".to_owned(), vec![font])]),
        defaults: json!({"fontFamily": "Arial", "fontSize": 12}),
        authoritative_shaping: true,
        ..MeasurementConfig::default()
    }
}
fn text(id: &str, t: &str) -> Value {
    json!({"kind":"paragraph","id":id,"runs":[{"kind":"text","text":t}]})
}
fn pad() -> Value { json!({"left":7.2,"right":7.2,"top":0,"bottom":0}) }
fn cell(id: &str, tw: f64, blocks: Vec<Value>) -> Value {
    json!({"id":id,"widthType":"dxa","widthValue":tw,"padding":pad(),"blocks":blocks})
}
fn table(id: &str, tw: f64, mode: u8, layout: &str, cols: &[f64], rows: Vec<Vec<Value>>) -> Value {
    let rows: Vec<Value> = rows.into_iter().enumerate().map(|(i,c)| json!({"id":i,"cells":c})).collect();
    json!({"kind":"table","id":id,"tableLayout":layout,"widthType":"dxa","width":tw,"compatibilityMode":mode,
        "cellMarginLeft":7.2,"cellMarginRight":7.2,
        "columnWidths": cols.iter().map(|c| c/15.0).collect::<Vec<_>>(), "rows":rows})
}
fn parse(v: Value) -> TableBlock { let mut v=v; v.as_object_mut().unwrap().remove("kind"); serde_json::from_value(v).unwrap() }
fn dump(e: &TableExtent, name: &str) {
    println!("{name}: cols {:?} total {:.2} h {:.2}", e.column_widths.iter().map(|v| (v*100.0).round()/100.0).collect::<Vec<_>>(), e.total_width, e.total_height);
    for (ri,r) in e.rows.iter().enumerate() { for (ci,c) in r.cells.iter().enumerate() { for b in &c.blocks {
        match b { BlockExtent::Table(t) => dump(t, &format!("   {name} r{ri}c{ci} inner")),
                  BlockExtent::Paragraph(p) if p.lines.len()>1 => println!("   {name} r{ri}c{ci} lines {} starts {:?}", p.lines.len(), p.lines.iter().map(|l| l.head_char).collect::<Vec<_>>()),
                  _ => () } } } }
}

#[allow(dead_code)]
fn probe() {
    crate::with_private_measure_fonts(|| {
        let c = config();
        for mode in [14u8, 15] {
            // The layout Word itself stores for a table inserted in a cell: inner width = the cell's content width.
            for inner_w in [4350.0, 4572.0, 4788.0] {
                let inner = table("in", inner_w, mode, "autofit", &[inner_w/2.0, inner_w/2.0], vec![vec![
                    cell("a", inner_w/2.0, vec![text("a","one")]), cell("b", inner_w/2.0, vec![text("b","two")])]]);
                let outer = table("out", 9576.0, mode, "autofit", &[4788.0,4788.0], vec![vec![
                    cell("x",4788.0, vec![inner, text("e","")]), cell("y",4788.0, vec![text("n","neighbour text")])]]);
                let e = measure_table(&mut parse(outer), 638.4, &c).unwrap();
                dump(&e, &format!("A stable mode{mode} inner {inner_w}"));
            }
        }
        // C: inner has room for the word when its columns give way unevenly
        let inner = table("in", 4000.0, 15, "autofit", &[1500.0, 2500.0], vec![vec![
            cell("a",1500.0, vec![text("a","Acknowledgement")]), cell("b",2500.0, vec![text("b","ok")])]]);
        let outer = table("out", 6000.0, 15, "fixed", &[3000.0,3000.0], vec![vec![
            cell("x",3000.0, vec![inner, text("e","")]), cell("y",3000.0, vec![text("n","n")])]]);
        dump(&measure_table(&mut parse(outer.clone()), 638.4, &c).unwrap(), "C word");
        // C2: the same table with nothing around it, given the cell's content width as its own width
        let alone = table("in", (3000.0-216.0), 15, "autofit", &[1500.0, 2500.0], vec![vec![
            cell("a",1500.0, vec![text("a","Acknowledgement")]), cell("b",2500.0, vec![text("b","ok")])]]);
        dump(&measure_table(&mut parse(alone), 185.6, &c).unwrap(), "C2 alone");
        // D: outer fixed, stale first row
        let inner = table("in", 2000.0, 15, "autofit", &[2000.0], vec![vec![cell("a",2000.0, vec![text("a","x")])]]);
        let outer = table("out", 6000.0, 15, "fixed", &[2000.0,4000.0], vec![vec![
            cell("x",3000.0, vec![inner, text("e","")]), cell("y",3000.0, vec![text("n","n")])]]);
        dump(&measure_table(&mut parse(outer), 638.4, &c).unwrap(), "D fixed outer");
        // E: outer in percent
        for iw in [3000.0, 5400.0] {
        let inner = table("in", iw, 15, "autofit", &[iw], vec![vec![cell("a",iw, vec![text("a","x")])]]);
        let mut outer = table("out", 5000.0, 15, "autofit", &[4680.0,4680.0], vec![vec![
            cell("x",4680.0, vec![inner, text("e","")]), cell("y",4680.0, vec![text("n","neighbour")])]]);
        outer["widthType"]=json!("pct");
        dump(&measure_table(&mut parse(outer), 624.0, &c).unwrap(), &format!("E pct outer inner {iw}"));
        }
        // F: outer auto width without cell widths, declared grid
        let inner = table("in", 3000.0, 15, "autofit", &[3000.0], vec![vec![cell("a",3000.0, vec![text("a","x")])]]);
        let mut outer = table("out", 0.0, 15, "autofit", &[4680.0,4680.0], vec![vec![
            cell("x",4680.0, vec![inner, text("e","")]), cell("y",4680.0, vec![text("n","neighbour")])]]);
        outer["widthType"]=json!("auto");
        dump(&measure_table(&mut parse(outer), 624.0, &c).unwrap(), "F auto outer, stated cells");
        // G: thin border, no nested table at all: a plain Word table
        for bw in [0.0, 0.67] {
        let mut outer = table("out", 9360.0, 15, "autofit", &[1000.0,8360.0], vec![vec![
            cell("x",1000.0, vec![text("a","Acknowledgement of everything")]), cell("y",8360.0, vec![text("n","neighbour")])]]);
        if bw>0.0 { for i in 0..2 { outer["rows"][0]["cells"][i]["borders"]=json!({"left":{"width":bw,"style":"solid"},"right":{"width":bw,"style":"solid"}}); } }
        dump(&measure_table(&mut parse(outer), 624.0, &c).unwrap(), &format!("G plain border {bw}"));
        }
        // H: cost
        for n in [500usize, 2000] {
            let rows = (0..n).map(|i| { let inner = table("in", 4000.0, 15, "autofit", &[2000.0,2000.0], vec![vec![
                cell("a",2000.0, vec![text("a","some words here")]), cell("b",2000.0, vec![text("b","two")])]]);
                vec![cell(&format!("x{i}"),4680.0, vec![inner, text("e","")]), cell(&format!("y{i}"),4680.0, vec![text("n","neighbour of it")])] }).collect();
            let mut t = parse(table("out", 9360.0, 15, "autofit", &[4680.0,4680.0], rows));
            let s = std::time::Instant::now(); let _ = measure_table(&mut t, 624.0, &c).unwrap();
            println!("H rows {n}: {:?}", s.elapsed());
        }
    });
}

struct Rng(u64);
impl Rng {
    fn n(&mut self, n: u64) -> u64 { self.0 ^= self.0 << 13; self.0 ^= self.0 >> 7; self.0 ^= self.0 << 17; (self.0 >> 11) % n }
    fn pick<T: Copy>(&mut self, v: &[T]) -> T { v[self.n(v.len() as u64) as usize] }
}
const TEXTS: [&str; 6] = ["x", "two words", "Acknowledgement", "a longer sentence with several ordinary words in it", "Responsibilities and Acknowledgements", ""];
fn broken(p: &crate::types::ParagraphBlock, e: &crate::types::ParagraphExtent) -> usize {
    let t: Vec<char> = p.runs.iter().filter_map(|r| match r { crate::types::Run::Text(r) => Some(r.text.clone()), _ => None }).collect::<String>().chars().collect();
    e.lines.iter().skip(1).filter(|l| { let h = l.head_char as usize; h > 0 && h <= t.len() && t[h - 1] != ' ' }).count()
}
// (words broken in outer paragraphs, words broken in nested ones, nested tables wider than their cell by more than their own margins)
fn check(t: &TableBlock, e: &TableExtent, depth: usize, out: &mut [usize; 3], fits: &mut bool) {
    for (r, er) in t.rows.iter().zip(&e.rows) { for (i, (c, ec)) in r.cells.iter().zip(&er.cells).enumerate() {
        let p = c.padding.as_ref().unwrap();
        let room = e.column_widths[i] - p.left - p.right;
        for (b, eb) in c.blocks.iter().zip(&ec.blocks) { match (b, eb) {
            (LayoutBlock::Paragraph(p), BlockExtent::Paragraph(ep)) => out[depth.min(1)] += broken(p, ep),
            (LayoutBlock::Table(n), BlockExtent::Table(en)) => {
                let hang = if n.compatibility_mode.unwrap_or(12) <= 14 && !matches!(n.justification.as_deref(), Some("center" | "right")) {
                    n.cell_margin_left.unwrap_or(0.0) + n.cell_margin_right.unwrap_or(0.0).min(p.right) } else { 0.0 };
                if en.total_width > room + hang + 0.01 { out[2] += 1; }
                if n.width_type.as_deref() == Some("dxa") && n.width.unwrap_or(0.0) / 15.0 > room + hang + 0.001 { *fits = false; }
                check(n, en, depth + 1, out, fits);
            }
            _ => (),
        } }
    } }
}
fn why(t: &TableBlock, e: &TableExtent, case: usize, c: &MeasurementConfig) {
    let outer_known = !has_unknown_content_widths(t, table_content_widths(t, 624.0, c).as_deref());
    for (r, er) in t.rows.iter().zip(&e.rows) { for (i, (cl, ec)) in r.cells.iter().zip(&er.cells).enumerate() {
        for (b, eb) in cl.blocks.iter().zip(&ec.blocks) { if let (LayoutBlock::Table(n), BlockExtent::Table(en)) = (b, eb) {
            let mut o = [0; 3]; let mut f = true; check(n, en, 1, &mut o, &mut f);
            if o[1] == 0 { continue; }
            let w = table_content_widths(n, 624.0, c);
            let need = if has_unknown_content_widths(n, w.as_deref()) { -1.0 } else { let mut m = vec![0.0_f64; en.column_widths.len()];
                for row in w.unwrap() { for (k, v) in row.into_iter().enumerate() { m[k] = m[k].max(v.unwrap().0); } } m.iter().sum::<f64>() };
            println!("Y\t{case}\t{i}\tlay {:?}\ttype {:?}\tindent {:?}\twords {need:.2}\tgot {:.2}\tasked {:?}\touter {:.2} known {outer_known}\tbroken {}",
                n.table_layout.as_deref(), n.width_type.as_deref(), n.indent, en.total_width, n.width.map(|w| w / 15.0), e.total_width, o[1]);
        } }
    } }
}
#[test]
fn fuzz() {
    crate::with_private_measure_fonts(|| {
        let c = config();
        let mut g = Rng(0x9E3779B97F4A7C15);
        for case in 0..6000 {
            let mode = g.pick(&[12u8, 14, 15, 15]);
            let ol = g.pick(&["autofit", "autofit", "autofit", "fixed"]);
            let wt = g.pick(&["dxa", "dxa", "pct", "auto"]);
            let ncol = 1 + g.n(3) as usize; let nrow = 1 + g.n(2) as usize;
            let grid: Vec<f64> = (0..ncol).map(|_| 1200.0 + 300.0 * g.n(12) as f64).collect();
            let stated = g.n(5) != 0; let border = g.pick(&[0.0, 0.0, 0.67, 2.0, 9.0]); let bidi = g.n(8) == 0;
            let odd = g.n(6) == 0;
            let rows: Vec<Vec<Value>> = (0..nrow).map(|r| (0..ncol).map(|k| {
                let mut blocks = vec![];
                if g.n(3) == 0 { blocks.push(text("p", g.pick(&TEXTS))); }
                if g.n(2) == 0 {
                    let icol = 1 + g.n(3) as usize; let iw = 600.0 + 300.0 * g.n(18) as f64;
                    let iw = if g.n(4) == 0 { grid[k] - 216.0 } else { iw };
                    let irow = 1 + g.n(2) as usize;
                    let ig: Vec<f64> = vec![iw / icol as f64; icol];
                    let deep = g.n(12) == 0;
                    let irows = (0..irow).map(|_| (0..icol).map(|q| {
                        let mut b = vec![text("t", g.pick(&TEXTS))];
                        if deep && q == 0 { b.insert(0, table("deep", 900.0, mode, "autofit", &[900.0], vec![vec![cell("d", 900.0, vec![text("d", g.pick(&TEXTS))])]])); }
                        cell("i", ig[q], b) }).collect()).collect();
                    let mut inner = table("in", iw, mode, g.pick(&["autofit", "autofit", "autofit", "fixed"]), &ig, irows);
                    match g.n(10) { 0 => { inner["widthType"] = json!("pct"); inner["width"] = json!(5000.0); }
                        1 => { inner["widthType"] = json!("auto"); inner["width"] = json!(0.0); }
                        2 => { inner["justification"] = json!("center"); } 3 => { inner["indent"] = json!(8.0); } _ => () }
                    if std::env::var("MRG").is_ok() && icol > 1 {
                        let mut h = Rng((case * 31 + r * 7 + k) as u64 * 104729 + 17); h.n(9);
                        let row = &mut inner["rows"].as_array_mut().unwrap()[0];
                        let w = iw / icol as f64;
                        if h.n(3) > 0 { let cells = row["cells"].as_array_mut().unwrap(); cells.truncate(1);
                            cells[0]["colSpan"] = json!(icol); cells[0]["widthValue"] = json!(w * icol as f64); }
                        else { row["cells"].as_array_mut().unwrap().remove(0); row["gridBefore"] = json!(1); }
                    }
                    blocks.push(inner);
                }
                blocks.push(text("e", g.pick(&TEXTS)));
                let w = if odd && r == 0 { grid[ncol - 1 - k] } else { grid[k] };
                let mut cl = cell(&format!("c{r}{k}"), w, blocks);
                if !stated { cl.as_object_mut().unwrap().remove("widthType"); cl.as_object_mut().unwrap().remove("widthValue"); }
                if border > 0.0 { cl["borders"] = json!({"left":{"width":border,"style":"solid"},"right":{"width":border,"style":"solid"}}); }
                cl
            }).collect()).collect();
            let mut rows = rows;
            if std::env::var("ODD").is_ok() { let mut h = Rng(case as u64 * 7919 + 13); for cl in rows.iter_mut().flatten() {
                let has = cl["blocks"].as_array().unwrap().iter().any(|b| b["kind"] == "table");
                match h.n(6) {
                    0 => cl["blocks"].as_array_mut().unwrap().push(json!({"kind":"image","id":"im","src":"x","width":h.pick(&[20.0, 60.0, 150.0]),"height":20.0,"anchor":{"offsetH":0.0,"offsetV":0.0}})),
                    1 if !has => cl["textDirection"] = json!("btLr"),
                    2 => cl["blocks"].as_array_mut().unwrap().push(json!({"kind":"paragraph","id":"neg","attrs":{"indent":{"left":-4.0}},"runs":[{"kind":"text","text":h.pick(&TEXTS)}]})),
                    _ => (),
                } } }
            let has = rows.iter().flatten().any(|c| c["blocks"].as_array().unwrap().iter().any(|b| b["kind"] == "table"));
            let tw = match wt { "dxa" => grid.iter().sum::<f64>(), "pct" => g.pick(&[2500.0, 5000.0]), _ => 0.0 };
            let mut o = table("out", tw, mode, ol, &grid, rows);
            o["widthType"] = json!(wt); if bidi { o["bidi"] = json!(true); }
            if !has && border > 0.0 {
                let mut q = o.clone();
                for r in q["rows"].as_array_mut().unwrap() { for cl in r["cells"].as_array_mut().unwrap() { cl.as_object_mut().unwrap().remove("borders"); } }
                let e = measure_table(&mut parse(q), 624.0, &c).unwrap();
                println!("X\t{case}\t{:?}", e.column_widths.iter().map(|v| (v * 100.0).round() / 100.0).collect::<Vec<_>>());
            }
            println!("J\t{case}\t{o}"); let mut t = parse(o);
            let e = measure_table(&mut t, 624.0, &c).unwrap();
            why(&t, &e, case, &c);
            let mut out = [0; 3]; let mut fits = true;
            check(&t, &e, 0, &mut out, &mut fits);
            println!("Z\t{case}\t{ol}/{wt}/m{mode}/st{stated}/b{border}/bidi{bidi}/odd{odd}/n{ncol}x{nrow}\t{has}\t{fits}\t{:?}\t{:.2}\t{:.2}\t{}\t{}\t{}",
                e.column_widths.iter().map(|v| (v * 100.0).round() / 100.0).collect::<Vec<_>>(), e.total_width, e.total_height, out[0], out[1], out[2]);
        }
    });
}

EOC
cat > /tmp/p/d.rs <<'EOC'
// appended to crates/docx-layout/src/measure_blocks.rs as `#[cfg(test)] mod probe3607`
use super::*;
use serde_json::{Value, json};

fn config() -> MeasurementConfig {
    let font = crate::register_measure_font(include_bytes!(
        "../../ooxml-text/tests/fonts/LiberationSans-Regular.ttf"
    ))
    .unwrap();
    MeasurementConfig {
        font_chains: BTreeMap::from([("arial|0|0".to_owned(), vec![font])]),
        defaults: json!({"fontFamily": "Arial", "fontSize": 12}),
        authoritative_shaping: true,
        ..MeasurementConfig::default()
    }
}
fn text(id: &str, t: &str) -> Value {
    json!({"kind":"paragraph","id":id,"runs":[{"kind":"text","text":t}]})
}
fn pad() -> Value { json!({"left":7.2,"right":7.2,"top":0,"bottom":0}) }
fn cell(id: &str, tw: f64, blocks: Vec<Value>) -> Value {
    json!({"id":id,"widthType":"dxa","widthValue":tw,"padding":pad(),"blocks":blocks})
}
fn table(id: &str, tw: f64, mode: u8, layout: &str, cols: &[f64], rows: Vec<Vec<Value>>) -> Value {
    let rows: Vec<Value> = rows.into_iter().enumerate().map(|(i,c)| json!({"id":i,"cells":c})).collect();
    json!({"kind":"table","id":id,"tableLayout":layout,"widthType":"dxa","width":tw,"compatibilityMode":mode,
        "cellMarginLeft":7.2,"cellMarginRight":7.2,
        "columnWidths": cols.iter().map(|c| c/15.0).collect::<Vec<_>>(), "rows":rows})
}
fn parse(v: Value) -> TableBlock { let mut v=v; v.as_object_mut().unwrap().remove("kind"); serde_json::from_value(v).unwrap() }
fn dump(e: &TableExtent, name: &str) {
    println!("{name}: cols {:?} total {:.2} h {:.2}", e.column_widths.iter().map(|v| (v*100.0).round()/100.0).collect::<Vec<_>>(), e.total_width, e.total_height);
    for (ri,r) in e.rows.iter().enumerate() { for (ci,c) in r.cells.iter().enumerate() { for b in &c.blocks {
        match b { BlockExtent::Table(t) => dump(t, &format!("   {name} r{ri}c{ci} inner")),
                  BlockExtent::Paragraph(p) if p.lines.len()>1 => println!("   {name} r{ri}c{ci} lines {} starts {:?}", p.lines.len(), p.lines.iter().map(|l| l.head_char).collect::<Vec<_>>()),
                  _ => () } } } }
}

#[test]
fn neighbours() {
    crate::with_private_measure_fonts(|| {
        let c = config();
        for mode in [14u8, 15] { for what in ["text", "table that fits", "auto table", "pct table", "indented table", "vertical text", "anchored image"] {
            let inner = table("in", 4200.0, mode, "autofit", &[2100.0, 2100.0], vec![vec![
                cell("a", 2100.0, vec![text("a", "Responsibilities")]), cell("b", 2100.0, vec![text("b", "Acknowledgement")])]]);
            let mut second = table("n2", 1500.0, mode, "autofit", &[1500.0], vec![vec![cell("s", 1500.0, vec![text("s", "x")])]]);
            let mut blocks = vec![text("n", "neighbour text")];
            match what { "text" => (), "vertical text" => (),
                "anchored image" => blocks.push(json!({"kind":"image","id":"im","src":"x","width":40.0,"height":40.0,"anchor":{"offsetH":0.0,"offsetV":0.0}})),
                w => { match w { "auto table" => { second["widthType"] = json!("auto"); second["width"] = json!(0.0); }
                        "pct table" => { second["widthType"] = json!("pct"); second["width"] = json!(2500.0); }
                        "indented table" => { second["indent"] = json!(5.0); } _ => () }
                    blocks.push(second); } }
            let mut y = cell("y", 7080.0, blocks);
            if what == "vertical text" { y["textDirection"] = json!("btLr"); }
            let outer = table("out", 9360.0, mode, "autofit", &[2280.0, 7080.0], vec![vec![cell("x", 2280.0, vec![inner, text("e", "")]), y]]);
            let mut o = outer; o["rows"][0]["height"] = json!(100.0);
            dump(&measure_table(&mut parse(o), 624.0, &c).unwrap(), &format!("K mode{mode} beside {what}"));
        } }
    });
}

EOC
cat > /tmp/p/compare.py <<'EOC'
import sys,collections
d=sys.argv[1]
def load(n):
    r={}
    for l in open(f"{d}/{n}.log"):
        i=l.find("Z\t")
        if i>=0:
            f=l[i:].rstrip("\n").split("\t"); r[int(f[1])]=f[2:]
    return r
p,m=load(sys.argv[2]),load(sys.argv[3]); print(len(p),len(m))
c=collections.Counter(); ex=collections.defaultdict(list)
def add(k,i): c[k]+=1; ex[k].append(i)
for i in sorted(m):
    a,b=p[i],m[i]; has=b[1]=="true"; fits=b[2]=="true"; same=a[3:]==b[3:]
    g=("nested " if has else "plain ")+("fits-on-main " if fits else "too-wide-on-main ")
    add(g+("same" if same else "DIFF"),i)
    for k,n in ((6,"outer words"),(7,"inner words"),(8,"overflows")):
        x,y=int(a[k]),int(b[k])
        if x>y: add(g+n+" WORSE",i)
        elif x<y: add(g+n+" better",i)
    if abs(float(a[4])-float(b[4]))>0.05: add(g+"total width changed "+b[0].split("/")[1],i)
for k in sorted(c): print(c[k],k,ex[k][:4])
for k in ex:
    if "WORSE" in k or k in("nested fits-on-main DIFF","plain fits-on-main DIFF"):
        print("==",k)
        for i in ex[k][:3]: print(i,m[i][0],"\n  main",m[i][3:],"\n  pr  ",p[i][3:])

import json
def raw(n,want):
    j={};y=collections.defaultdict(list)
    for l in open(f"{d}/{n}.log"):
        for t in "JY":
            i=l.find(t+"\t")
            if 0<=i<=60 and (i==0 or l[i-1]==" "):
                f=l[i:].rstrip("\n").split("\t")
                if f[1].isdigit() and int(f[1]) in want:
                    if t=="J": j[int(f[1])]=json.loads(f[2])
                    else: y[int(f[1])].append(" ".join(f[2:]))
                break
    return j,y
def short(b):
    if b["kind"]=="paragraph": return "P"+repr(b["runs"][0]["text"][:16])+(" neg" if "attrs" in b else "")
    if b["kind"]=="image": return f"IMG{b['width']}"
    return f"T[{b['tableLayout']} {b['widthType']} {round(b['width']/15,1)} ind{b.get('indent')} grid{[round(x,1) for x in b['columnWidths']]} "+" | ".join(";".join(short(x) for x in c["blocks"]) for r in b["rows"] for c in r["cells"])+"]"
bad=[]
for k in sorted(ex):
    if "nested" in k and "WORSE" in k: bad+=[i for i in ex[k] if i not in bad]
if "main" in sys.argv[3]:
    j,yh=raw(sys.argv[2],set(bad)); jm,ym=raw(sys.argv[3],set(bad))
    for i in (bad if len(bad)<16 else bad[-14:]):
        print("##",i,m[i][0],"main",m[i][3:],"pr",p[i][3:])
        for row in j[i]["rows"]:
            for q in row["cells"]: print("   cell",round(q.get("widthValue",0)/15,1),q.get("textDirection",""),"; ".join(short(b) for b in q["blocks"]))
        for a in yh[i]: print("   PR  ",a)
        for a in ym[i]: print("   MAIN",a)

EOC
echo "== unit on head"; cargo test -q -p betteroffice-docx-layout --lib 2>&1 | grep -E "^error|^  *-->|panicked|FAILED|failed|expected|test result" | head -60
for v in head old main; do
  case $v in head) r=$HEAD0;; old) r=e2c6f372e7;; main) r=85350da3d4;; esac
  git checkout -q $r -- crates/docx-layout/src
  cp /tmp/p/c.rs $M/probe3607c.rs; cp /tmp/p/d.rs $M/probe3607d.rs
  printf '\n#[cfg(test)]\n#[path = "probe3607c.rs"]\nmod probe3607c;\n#[cfg(test)]\n#[path = "probe3607d.rs"]\nmod probe3607d;\n' >> $F
  cargo test -q -p betteroffice-docx-layout --lib probe3607c::fuzz -- --nocapture > /tmp/p/$v.log 2>&1; echo "$v fuzz $?"
  ODD=1 cargo test -q -p betteroffice-docx-layout --lib probe3607c::fuzz -- --nocapture > /tmp/p/$v-odd.log 2>&1; echo "$v odd $?"
  MRG=1 cargo test -q -p betteroffice-docx-layout --lib probe3607c::fuzz -- --nocapture > /tmp/p/$v-mrg.log 2>&1; echo "$v mrg $?"
  cargo test -q -p betteroffice-docx-layout --lib probe3607d -- --nocapture > /tmp/p/$v-d.log 2>&1; echo "$v d $?"
done
grep -E "^error|panicked" /tmp/p/*.log | head
grep -E "^ *K" /tmp/p/head-d.log | grep -v "r0c1 inner"
for o in "" -odd -mrg; do for b in main old; do echo "== head$o vs $b"; python3 /tmp/p/compare.py /tmp/p head$o $b$o; done; done
echo "== new tests on old source"
git checkout -q $HEAD0 -- crates/docx-layout/src
git show e2c6f372e7:$F > /tmp/p/old.rs; git show $HEAD0:$F > /tmp/p/new.rs
python3 - <<'EOP'
o=open('/tmp/p/old.rs').read(); n=open('/tmp/p/new.rs').read()
i=n.index('    #[test]\n    fn the_words_of_a_nested_table_count'); a='    #[test]\n    fn a_nested_table_is_not_narrowed_below'; j=n.index(a)
open('crates/docx-layout/src/measure_blocks.rs','w').write(o.replace(a,n[i:j]+a))
EOP
git checkout -q e2c6f372e7 -- crates/docx-layout/src/table_grid.rs
cargo test -q -p betteroffice-docx-layout --lib nested_table_count 2>&1 | grep -E "^error|panicked|expected|FAILED|test result|^    measure" | head -30
