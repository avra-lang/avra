// EQUALITY in Rust: records and enums told apart by a derived `==`, in a `Vec` searched and as the keys of a `HashMap`.
#[path = "../../part/part.rs"]
mod part;
use part::{asked, begun, refused, size};
use std::collections::HashMap;

#[derive(PartialEq)]
struct Item { shelf: String, place: i64, sold: bool }
#[derive(PartialEq)]
enum Step { Halt, Move(i64, i64), Say(String) }
#[derive(PartialEq, Eq, Hash, Clone, Copy)]
struct Spot { x: i64, y: i64 }

fn item(i: i64) -> Item {
    Item { shelf: format!("shelf {}", i % 7), place: i, sold: i % 3 == 0 }
}

fn step(i: i64) -> Step {
    if i == 0 {
        Step::Halt
    } else if i % 2 == 0 {
        Step::Move(i % 5, i)
    } else {
        Step::Say(format!("step {i}"))
    }
}

fn places_of<T: PartialEq>(xs: &[T], sought: &[T]) -> i64 {
    sought.iter().map(|w| xs.iter().position(|x| x == w).map_or(-1, |at| at as i64)).sum()
}

fn find<T: PartialEq>(name: &'static str, n: i64, rounds: i64, made: fn(i64) -> T) {
    let xs: Vec<T> = (0..n).map(made).collect();
    let sought: Vec<T> = (0..n).map(made).collect();
    let part = begun(name);
    let mut t = 0;
    for r in 0..rounds {
        t += places_of(std::hint::black_box(&xs), &sought) ^ r;
    }
    part.told(t);
}

fn record_keys(n: i64) {
    let part = begun("record_keys");
    let mut m: HashMap<Spot, i64> = HashMap::new();
    for i in 0..n {
        let k = i * 7919 % 100003;
        *m.entry(Spot { x: k % 317, y: k / 317 }).or_insert(0) += i;
    }
    part.told(m.iter().map(|(at, v)| (at.x + at.y * 317) ^ v).sum());
}

fn main() {
    match asked().as_str() {
        "find_records" => find("find_records", size("SOUGHT"), size("SOUGHT_ROUNDS"), item),
        "find_enums" => find("find_enums", size("SOUGHT"), size("SOUGHT_ROUNDS"), step),
        "record_keys" => record_keys(size("COUNTED")),
        other => refused(&format!("no part `{other}`")),
    }
}
