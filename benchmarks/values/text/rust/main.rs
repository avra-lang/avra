// TEXT in Rust: joined, split, cut and read as numbers; and the keys of a map, filled and read.
#[path = "../../part/part.rs"]
mod part;
use part::{asked, begun, refused, size};
use std::collections::HashMap;

fn words(n: i64, rounds: i64) {
    let part = begun("words");
    let mut t = 0;
    for r in 0..rounds {
        let line = (0..n).map(|i| format!("item-{}", i + r)).collect::<Vec<_>>().join(",");
        // each word is a text of its own, as the invariant asks: no slice of the line
        let parts: Vec<String> = line.split(',').map(str::to_string).collect();
        let kept: Vec<String> = parts.iter().filter(|p| p.ends_with('7')).map(|p| p[5..].to_string()).collect();
        t += line.len() as i64 + parts.len() as i64 + kept.iter().map(|k| k.parse().unwrap_or(0)).sum::<i64>();
    }
    part.told(t);
}

fn text_keys(n: i64) {
    let keys: Vec<String> = (0..n).map(|i| format!("key:{}", i * 7919 % 1000003)).collect();
    let part = begun("text_keys");
    let mut m: HashMap<String, i64> = HashMap::new();
    for (k, i) in keys.iter().zip(0..) {
        m.insert(k.clone(), i);
    }
    let mut t = 0;
    for _ in 0..3 {
        t += keys.iter().map(|k| m.get(k).copied().unwrap_or(0)).sum::<i64>();
    }
    part.told(t);
}

fn main() {
    match asked().as_str() {
        "words" => words(size("WORDS"), size("ROUNDS")),
        "text_keys" => text_keys(size("KEYS")),
        other => refused(&format!("no part `{other}`")),
    }
}
