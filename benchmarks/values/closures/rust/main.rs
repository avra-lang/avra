// CLOSURES in Rust: a map, a filter and a fold over a `Vec`, and the same work with each list made.
#[path = "../../part/part.rs"]
mod part;
use part::{asked, begun, refused, size};
use std::hint::black_box;

fn chain(xs: &[i64], rounds: i64) {
    let part = begun("chain");
    let t = (0..rounds).map(|r| xs.iter().map(|x| x * 3 + r).filter(|x| x % 2 == 0).fold(0, |a, x| a + x)).sum();
    part.told(t);
}

fn comprehensions(xs: &[i64], rounds: i64) {
    let part = begun("comprehensions");
    let mut t = 0;
    for r in 0..rounds {
        // each list is held whole, as the invariant asks: two lists made a round
        let ys: Vec<i64> = black_box(xs.iter().map(|x| x * 3 + r).collect());
        let evens: Vec<i64> = black_box(ys.iter().copied().filter(|y| y % 2 == 0).collect());
        t += evens.iter().sum::<i64>();
    }
    part.told(t);
}

fn main() {
    let xs: Vec<i64> = (0..size("N")).map(|i| i % 1000).collect();
    match asked().as_str() {
        "chain" => chain(&xs, size("ROUNDS")),
        "comprehensions" => comprehensions(&xs, size("ROUNDS")),
        other => refused(&format!("no part `{other}`")),
    }
}
