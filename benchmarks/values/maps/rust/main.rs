// MAPS in Rust: `HashMap` with its default hasher, keyed by whole numbers, counting.
#[path = "../../part/part.rs"]
mod part;
use part::{asked, begun, refused, size};
use std::collections::HashMap;

fn int_keys(n: i64) {
    let part = begun("int_keys");
    let mut m: HashMap<i64, i64> = HashMap::new();
    for i in 0..n {
        *m.entry(i * 7919 % 100003).or_insert(0) += i;
    }
    part.told(m.iter().map(|(k, v)| k ^ v).sum());
}

fn main() {
    match asked().as_str() {
        "int_keys" => int_keys(size("COUNTED")),
        other => refused(&format!("no part `{other}`")),
    }
}
