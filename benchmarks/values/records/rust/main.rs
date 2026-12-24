// RECORDS in Rust: read from a `Vec`, written in one, built, and changed by struct update and by a field write.
#[path = "../../part/part.rs"]
mod part;
use part::{asked, begun, refused, size};
use std::hint::black_box;
use std::rc::Rc;

struct Pair { a: i64, b: i64 }
struct Point { a: f64, b: f64 }
struct User { name: String, age: i64 }
#[allow(dead_code)]
struct Order { id: i64, customer: Rc<str>, cents: i64, paid: bool }
struct Count { x: i64, v: i64, m: i64 }
struct Body { x: f64, v: f64, m: f64 }
#[derive(Clone, Copy)]
struct Mover { x: i64, y: i64, vx: i64, vy: i64 }
struct Account { owner: String, x: i64, y: i64 }

fn pairs_sum(ps: &[Pair], r: i64) -> i64 {
    ps.iter().map(|p| (p.a ^ r) + p.b).sum()
}

fn read_ints(n: i64, rounds: i64) {
    let ps: Vec<Pair> = (0..n).map(|i| Pair { a: i % 1000, b: i }).collect();
    let part = begun("read_ints");
    let t = (0..rounds).map(|r| pairs_sum(&ps, r)).sum();
    part.told(t);
}

fn points_sum(ps: &[Point], r: f64) -> f64 {
    let mut t = 0.0;
    for p in ps {
        t += p.a * r + p.b;
    }
    t
}

fn read_floats(n: i64, rounds: i64) {
    let ps: Vec<Point> = (0..n).map(|i| Point { a: (i % 1000) as f64, b: i as f64 }).collect();
    let part = begun("read_floats");
    let mut t = 0.0;
    for r in 0..rounds {
        t += points_sum(&ps, r as f64);
    }
    part.told(t as i64);
}

fn users_sum(us: &[User], r: i64) -> i64 {
    us.iter().map(|u| (u.age ^ r) + u.name.len() as i64).sum()
}

fn read_texts(n: i64, rounds: i64) {
    let us: Vec<User> = (0..n).map(|i| User { name: format!("user{i}"), age: i % 90 }).collect();
    let part = begun("read_texts");
    let t = (0..rounds).map(|r| users_sum(&us, r)).sum();
    part.told(t);
}

fn orders(n: i64, names: &[Rc<str>]) -> Vec<Order> {
    (0..n)
        .map(|i| Order { id: i, customer: names[i as usize % names.len()].clone(), cents: i * 37 % 10000, paid: i % 3 == 0 })
        .collect()
}

fn build(n: i64, rounds: i64) {
    let names: Vec<Rc<str>> = (0..1000).map(|i| format!("customer {i}").into()).collect();
    let part = begun("build");
    let mut t = 0;
    for r in 0..rounds {
        // held whole, or the list only its last order is read of is never made
        let os = black_box(orders(n + r, &names));
        t += os.len() as i64 + os[os.len() - 1].cents;
    }
    part.told(t);
}

fn write_ints(n: i64, rounds: i64) {
    let mut cs: Vec<Count> = (0..n).map(|i| Count { x: i, v: 3, m: 5 }).collect();
    let part = begun("write_ints");
    for _ in 0..rounds {
        for c in &mut cs {
            c.x += c.v * c.m;
        }
    }
    part.told(cs.iter().map(|c| c.x).sum());
}

fn write_floats(n: i64, rounds: i64) {
    let mut bs: Vec<Body> = (0..n).map(|i| Body { x: i as f64, v: 1.5, m: 0.5 }).collect();
    let part = begun("write_floats");
    for _ in 0..rounds {
        for b in &mut bs {
            b.x += b.v * b.m;
        }
    }
    part.told(bs.iter().map(|b| b.x).sum::<f64>() as i64);
}

fn moved(p: Mover, i: i64) -> Mover {
    Mover { x: p.x.wrapping_mul(31).wrapping_add(p.vx) ^ i, y: p.y.wrapping_mul(17).wrapping_add(p.vy) ^ p.x, ..p }
}

fn with_ints(turns: i64) {
    let part = begun("with_ints");
    let mut p = Mover { x: 1, y: 2, vx: 3, vy: 4 };
    for i in 0..turns {
        p = moved(p, i);
    }
    part.told(p.x ^ p.y);
}

fn credited(a: Account, i: i64) -> Account {
    Account { x: a.x.wrapping_mul(31).wrapping_add(i), y: a.y.wrapping_mul(17) ^ a.x, ..a }
}

fn with_text(turns: i64) {
    let part = begun("with_text");
    let mut a = Account { owner: format!("ada{turns}"), x: 1, y: 2 };
    for i in 0..turns {
        a = credited(a, i);
    }
    part.told(a.x ^ a.y ^ a.owner.len() as i64);
}

fn set_fields(turns: i64) {
    let part = begun("set_fields");
    let mut a = Account { owner: format!("ada{turns}"), x: 1, y: 2 };
    for i in 0..turns {
        a.x = a.x.wrapping_mul(31).wrapping_add(i);
        a.y = a.y.wrapping_mul(17) ^ a.x;
    }
    part.told(a.x ^ a.y ^ a.owner.len() as i64);
}

fn main() {
    match asked().as_str() {
        "read_ints" => read_ints(size("PAIRS"), size("PAIRS_ROUNDS")),
        "read_floats" => read_floats(size("PAIRS"), size("PAIRS_ROUNDS")),
        "read_texts" => read_texts(size("USERS"), size("USERS_ROUNDS")),
        "build" => build(size("ORDERS"), size("ORDERS_ROUNDS")),
        "write_ints" => write_ints(size("BODIES"), size("BODIES_ROUNDS")),
        "write_floats" => write_floats(size("BODIES"), size("BODIES_ROUNDS")),
        "with_ints" => with_ints(size("WITH_INTS_TURNS")),
        "with_text" => with_text(size("WITH_TEXT_TURNS")),
        "set_fields" => set_fields(size("SET_FIELDS_TURNS")),
        other => refused(&format!("no part `{other}`")),
    }
}
