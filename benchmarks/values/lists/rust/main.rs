// LISTS in Rust: a `Vec` summed, sorted four ways, and a matrix of them multiplied.
#[path = "../../part/part.rs"]
mod part;
use part::{asked, begun, refused, size};

#[allow(dead_code)]
struct Pair { key: i64, tag: i64 }
#[allow(dead_code)]
struct Row { key: i64, name: String }

fn list_sum(xs: &[i64], r: i64) -> i64 {
    xs.iter().map(|x| x ^ r).sum()
}

fn sum_ints(n: i64, rounds: i64) {
    let xs: Vec<i64> = (0..n).map(|i| i * 7 % 1000).collect();
    let part = begun("sum_ints");
    let t = (0..rounds).map(|r| list_sum(&xs, r)).sum();
    part.told(t);
}

/// A number of 20 bits that `i` alone decides, in no order.
fn mixed(i: i64) -> i64 {
    let x = (i + 1).wrapping_mul(-7046029254386353131);
    let y = (x ^ (x >> 29)).wrapping_mul(-4658895280553007687);
    (y ^ (y >> 32)) & 1048575
}

fn sort_ints(n: i64) {
    let mut pairs: Vec<Pair> = (0..n).map(|i| Pair { key: mixed(i), tag: i }).collect();
    let part = begun("sort_ints");
    pairs.sort_by(|a, b| a.key.cmp(&b.key));
    part.told(pairs.iter().zip(0..).map(|(p, i)| p.key * (i % 7)).sum());
}

fn rows(n: i64) -> Vec<Row> {
    (0..n).map(|i| Row { key: mixed(i), name: format!("row{i}") }).collect()
}

/// Every key by where it stands, so an order that is wrong tells.
fn placed(rows: &[Row]) -> i64 {
    rows.iter().zip(0..).map(|(r, i)| r.key * (i % 7)).sum()
}

fn sort_boxes(n: i64) {
    let mut rs = rows(n);
    let part = begun("sort_boxes");
    rs.sort_by(|a, b| a.key.cmp(&b.key));
    part.told(placed(&rs));
}

fn sort_texts(n: i64) {
    let mut names: Vec<String> = (0..n).map(|i| format!("src/row{}", mixed(i))).collect();
    let part = begun("sort_texts");
    names.sort();
    part.told(names.iter().zip(0..).map(|(x, i)| x.as_bytes()[x.len() - 1] as i64 * (i % 7)).sum());
}

fn sort_by_key(n: i64) {
    let mut rs = rows(n);
    let part = begun("sort_by_key");
    rs.sort_by_key(|r| r.key);
    part.told(placed(&rs));
}

fn dot(a: &[f64], b: &[f64]) -> f64 {
    a.iter().zip(b).map(|(x, y)| x * y).sum()
}

fn times(a: &[Vec<f64>], b: &[Vec<f64>]) -> Vec<Vec<f64>> {
    let columns: Vec<Vec<f64>> = (0..b[0].len()).map(|j| b.iter().map(|row| row[j]).collect()).collect();
    a.iter().map(|row| columns.iter().map(|column| dot(row, column)).collect()).collect()
}

fn matrix(n: i64) {
    let a: Vec<Vec<f64>> = (0..n).map(|i| (0..n).map(|j| (i * j % 10) as f64).collect()).collect();
    let part = begun("matrix");
    let c = times(&a, &a);
    part.told(c.iter().flatten().sum::<f64>() as i64);
}

fn main() {
    match asked().as_str() {
        "sum_ints" => sum_ints(size("INTS"), size("INTS_ROUNDS")),
        "sort_ints" => sort_ints(size("SORTED")),
        "sort_boxes" => sort_boxes(size("SORTED")),
        "sort_texts" => sort_texts(size("SORTED")),
        "sort_by_key" => sort_by_key(size("SORTED")),
        "matrix" => matrix(size("MATRIX")),
        other => refused(&format!("no part `{other}`")),
    }
}
