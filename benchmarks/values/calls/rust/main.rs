// CALLS in Rust: a fn that calls itself, and a method called through `dyn`.
#[path = "../../part/part.rs"]
mod part;
use part::{asked, begun, refused, size};

fn fib(n: i64) -> i64 {
    if n < 2 { n } else { fib(n - 1) + fib(n - 2) }
}

fn recursion(n: i64) {
    let part = begun("recursion");
    part.told(fib(n));
}

trait Shape {
    fn area(&self) -> i64;
}

struct Square { s: i64 }
struct Oblong { w: i64, h: i64 }

impl Shape for Square {
    fn area(&self) -> i64 { self.s * self.s }
}

impl Shape for Oblong {
    fn area(&self) -> i64 { self.w * self.h }
}

fn shape(i: i64) -> Box<dyn Shape> {
    if i % 2 == 0 { Box::new(Square { s: i % 100 }) } else { Box::new(Oblong { w: i % 10, h: 3 }) }
}

fn dispatch(n: i64, rounds: i64) {
    let shapes: Vec<Box<dyn Shape>> = (0..n).map(shape).collect();
    let part = begun("dispatch");
    let mut t = 0;
    for _ in 0..rounds {
        t += shapes.iter().map(|s| s.area()).sum::<i64>();
    }
    part.told(t);
}

fn main() {
    match asked().as_str() {
        "recursion" => recursion(size("FIB")),
        "dispatch" => dispatch(size("SHAPES"), size("SHAPES_ROUNDS")),
        other => refused(&format!("no part `{other}`")),
    }
}
