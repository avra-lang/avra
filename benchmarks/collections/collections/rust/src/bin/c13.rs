use foldhash::{HashMap, HashMapExt};
use input::*;
use std::hint::black_box;
use std::time::Instant;

const TURNS: i64 = 10_000_000;

fn counted(keys: i64) -> i64 {
    let mut m: HashMap<i64, i64> = HashMap::new();
    for i in 0..TURNS {
        *m.entry(i * 7919 % keys).or_insert(0) += i;
    }
    m.len() as i64 + m.get(&1).copied().unwrap_or(0)
}

fn halves(keys: i64) -> HashMap<i64, i64> {
    (0..keys / 2).map(|k| (k * 2, k)).collect()
}

fn reads(keys: i64) -> i64 {
    let m = halves(keys);
    (0..TURNS).map(|i| m.get(&(i * 7919 % keys)).copied().unwrap_or(0)).sum()
}

fn asked(keys: i64) -> i64 {
    let m = halves(keys);
    (0..TURNS).filter(|i| m.contains_key(&(i * 7919 % keys))).count() as i64
}

fn built(keys: i64) -> i64 {
    let mut sum = 0;
    for _ in 0..TURNS / keys {
        let mut m: HashMap<i64, i64> = HashMap::new();
        for k in 0..keys {
            m.insert(k * 7919, k);
        }
        sum += black_box(&m).len() as i64;
    }
    sum
}

fn timed(row: &str, keys: i64, work: fn(i64) -> i64) {
    let t0 = Instant::now();
    let sum = black_box(work(black_box(keys)));
    report(row, sum, t0.elapsed());
}

fn main() {
    timed("C13s", 7, counted);
    timed("C13m", 1009, counted);
    timed("C13l", 100_003, counted);
    timed("C13r", 100_003, reads);
    timed("C13h", 100_003, asked);
    timed("C13b", 100, built);
}
