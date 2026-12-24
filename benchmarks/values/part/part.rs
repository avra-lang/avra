//! ONE PART OF A BENCHMARK, IN A PROCESS OF ITS OWN: the runner names the part in `BENCH_PART` and each size in
//! `BENCH_<SIZE>`, so what the system counts of the process is that part's alone. `avra/src/part.av` is the same.
use std::time::Instant;

/// The part the runner asks for.
pub fn asked() -> String {
    std::env::var("BENCH_PART").unwrap_or_default()
}

/// The size `name` of the benchmark's `[workload]`.
pub fn size(name: &str) -> i64 {
    let told = std::env::var(format!("BENCH_{name}")).ok().and_then(|v| v.parse().ok());
    told.unwrap_or_else(|| refused(&format!("BENCH_{name} names no size")))
}

/// A run nobody can answer, ended with why.
pub fn refused(why: &str) -> ! {
    eprintln!("{why}: `benchmarks/run.sh` hands a part its name and its sizes");
    std::process::exit(2)
}

/// A part whose input stands, and when its work began.
pub struct Part {
    name: &'static str,
    began: Instant,
}

pub fn begun(name: &'static str) -> Part {
    Part { name, began: Instant::now() }
}

impl Part {
    /// The part's rows: the time its work took to `answer`, the answer's witness, and the most memory it held.
    pub fn told(self, answer: i64) {
        let spent = self.began.elapsed().as_nanos() as f64;
        println!("{}_ms\t{}\tms\t1", self.name, spent / 1e6);
        println!("{}_sum\t{}\tanswer\t1", self.name, witness(answer));
        if let Some(held) = most_held() {
            println!("{}_kb\t{}\tKB\t1", self.name, held);
        }
    }
}

/// An answer as a number a row holds whole: both its halves in 32 bits.
fn witness(answer: i64) -> i64 {
    (answer ^ (answer >> 32)) & 0xffff_ffff
}

/// The most memory this process ever held, in KB, where the system tells it.
fn most_held() -> Option<i64> {
    let status = std::fs::read_to_string("/proc/self/status").ok()?;
    let line = status.lines().find(|l| l.starts_with("VmHWM:"))?;
    line[6..line.len() - 2].trim().parse().ok()
}
