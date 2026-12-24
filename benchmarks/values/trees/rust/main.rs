// TREES in Rust: an enum that holds itself, rebuilt and summed, and JSON read by hand into one.
#[path = "../../part/part.rs"]
mod part;
use part::{asked, begun, refused, size};

enum Tree {
    Leaf(i64),
    Node(Box<Tree>, Box<Tree>),
}

fn grown(depth: i64, n: i64) -> Tree {
    if depth == 0 {
        Tree::Leaf(n)
    } else {
        Tree::Node(Box::new(grown(depth - 1, n * 2)), Box::new(grown(depth - 1, n * 2 + 1)))
    }
}

fn bumped(t: &Tree) -> Tree {
    match t {
        Tree::Leaf(n) => Tree::Leaf(n + 1),
        Tree::Node(l, r) => Tree::Node(Box::new(bumped(l)), Box::new(bumped(r))),
    }
}

fn leaves_sum(t: &Tree) -> i64 {
    match t {
        Tree::Leaf(n) => *n,
        Tree::Node(l, r) => leaves_sum(l) + leaves_sum(r),
    }
}

fn rebuild(depth: i64, rounds: i64) {
    let part = begun("rebuild");
    let mut tree = grown(depth, 0);
    let mut t = 0;
    for _ in 0..rounds {
        tree = bumped(&tree);
        t += leaves_sum(&tree);
    }
    part.told(t);
}

enum Json {
    Null,
    Truth(bool),
    Number(i64),
    Text(String),
    Items(Vec<Json>),
    Fields(Vec<Field>),
}

struct Field { name: String, value: Json }

struct Parser { text: String, at: usize }

impl Parser {
    fn here(&self) -> u8 {
        self.text.as_bytes()[self.at]
    }

    fn blank(&mut self) {
        while self.here() <= 32 {
            self.at += 1;
        }
    }

    fn string(&mut self) -> String {
        let start = self.at + 1;
        self.at = start;
        while self.here() != b'"' {
            self.at += 1;
        }
        self.at += 1;
        self.text[start..self.at - 1].to_string()
    }

    fn number(&mut self) -> i64 {
        let mut n = 0;
        while self.here().is_ascii_digit() {
            n = n * 10 + (self.here() - b'0') as i64;
            self.at += 1;
        }
        n
    }

    fn items(&mut self) -> Vec<Json> {
        let mut xs = Vec::new();
        self.at += 1;
        while self.here() != b']' {
            xs.push(self.value());
            self.blank();
            if self.here() == b',' {
                self.at += 1;
            }
        }
        self.at += 1;
        xs
    }

    fn fields(&mut self) -> Vec<Field> {
        let mut fs = Vec::new();
        self.at += 1;
        while self.here() != b'}' {
            self.blank();
            let name = self.string();
            self.at += 1;
            fs.push(Field { name, value: self.value() });
            self.blank();
            if self.here() == b',' {
                self.at += 1;
            }
        }
        self.at += 1;
        fs
    }

    fn word(&mut self, n: usize, v: Json) -> Json {
        self.at += n;
        v
    }

    fn value(&mut self) -> Json {
        self.blank();
        match self.here() {
            b'"' => Json::Text(self.string()),
            b'[' => Json::Items(self.items()),
            b'{' => Json::Fields(self.fields()),
            b't' => self.word(4, Json::Truth(true)),
            b'f' => self.word(5, Json::Truth(false)),
            b'n' => self.word(4, Json::Null),
            _ => Json::Number(self.number()),
        }
    }
}

fn weight(j: &Json) -> i64 {
    match j {
        Json::Null => 1,
        Json::Truth(b) => if *b { 2 } else { 3 },
        Json::Number(n) => *n,
        Json::Text(s) => s.len() as i64,
        Json::Items(xs) => xs.iter().map(weight).sum(),
        Json::Fields(fs) => fs.iter().map(|f| f.name.len() as i64 + weight(&f.value)).sum(),
    }
}

fn json(n: i64) {
    let rows: Vec<String> = (0..n)
        .map(|i| format!("{{\"id\": {i}, \"name\": \"user number {i}\", \"tags\": [\"a\", \"bc\"], \"ok\": true}}"))
        .collect();
    let text = format!("[{}]\n", rows.join(","));
    let octets = text.len() as i64;
    let part = begun("json");
    let mut p = Parser { text, at: 0 };
    let read = p.value();
    part.told(weight(&read) + octets);
}

fn main() {
    match asked().as_str() {
        "rebuild" => rebuild(size("DEPTH"), size("DEPTH_ROUNDS")),
        "json" => json(size("JSON_ROWS")),
        other => refused(&format!("no part `{other}`")),
    }
}
