# Identity and permissions — probe sources

The sources behind docs/2026_11_27_AUTH.md, each run as a `[bin]` package by the `gate-builder` compiler built from `program` at b2d72c7. Earlier sections use names since retired (`Guarded`, `Principal`, `Seat`); the `Guarded` and `Principal` sources were re-run under `Policy` and `Actor`, with the same answers.

## `doc_example.av`

```avra
export enum BoardRole { Owner, Editor, Commenter, Viewer }

type Seat<R> = { who: int, role: R, share: int = 0, version: int = 0 }

trait Policy<R> {
    fn reads(m: Seat<R>) -> bool
    fn creates(m: Seat<R>) -> bool
    fn writes(m: Seat<R>, next: Self) -> bool
    fn removes(m: Seat<R>) -> bool
}

type Board = { id: int = 0, name: string, link: BoardRole? = null }

type Card = { id: int = 0, board: int, author: int, title: string, done: bool = false }

impl Policy<BoardRole> for Card {
    fn reads(m: Seat<BoardRole>) -> bool { true }
    fn creates(m: Seat<BoardRole>) -> bool {
        match m.role {
            .Owner or .Editor -> true
            .Commenter or .Viewer -> false
        }
    }
    fn writes(m: Seat<BoardRole>, next: Card) -> bool {
        match m.role {
            .Owner or .Editor -> next.author == self.author
            .Commenter -> self.author == m.who && next.author == self.author
            .Viewer -> false
        }
    }
    fn removes(m: Seat<BoardRole>) -> bool {
        match m.role {
            .Owner -> true
            .Editor or .Commenter -> self.author == m.who
            .Viewer -> false
        }
    }
}

impl Board {
    fn admits(m: Seat<BoardRole>, role: BoardRole) -> bool {
        match m.role {
            .Owner -> true
            .Editor -> match role { .Owner -> false, .Editor or .Commenter or .Viewer -> true }
            .Commenter or .Viewer -> false
        }
    }
}

fn readable<T: Policy<BoardRole>>(m: Seat<BoardRole>, rows: List<T>) -> List<T> { rows.filter(it.reads(m)) }

let c = Card { board: 1, author: 7, title: "a" }
let commenter = Seat { who: 7, role: BoardRole.Commenter }
let stranger = Seat { who: 8, role: BoardRole.Commenter }
let editor = Seat { who: 9, role: BoardRole.Editor }
let b = Board { id: 1, name: "b" }
println("writes own: ${c.writes(commenter, c with { done: true })}, writes other's: ${c.writes(stranger, c with { done: true })}")
println("editor steals authorship: ${c.writes(editor, c with { author: 9 })}, editor removes: ${c.removes(editor)}")
println("editor invites owner: ${b.admits(editor, .Owner)}, editor invites viewer: ${b.admits(editor, .Viewer)}")
println("readable: ${readable(commenter, [c, c]).length}")
```

## `missing_verb.av`

```avra
enum BoardRole { Owner, Viewer }
type Seat<R> = { who: int, role: R }
trait Policy<R> {
    fn reads(m: Seat<R>) -> bool
    fn removes(m: Seat<R>) -> bool
}
type Card = { id: int = 0, author: int }
impl Policy<BoardRole> for Card {
    fn reads(m: Seat<BoardRole>) -> bool { true }
}
println("${Card { author: 1 }.reads(Seat { who: 1, role: BoardRole.Viewer })}")
```

## `or_bool.av`

```avra
enum Role { Owner, Editor, Viewer }
fn writes(r: Role, mine: bool) -> bool { r is .Owner or mine }
println("${writes(.Owner, false)}")
```

## `is_bool.av`

```avra
enum Role { Owner, Editor, Viewer }
fn writes(r: Role, mine: bool) -> bool { r is .Owner || mine }
println("${writes(.Viewer, true)}")
```

## `any_free.av`

```avra
fn ok() -> bool { any([true, false]) }
println("${ok()}")
```

## `any_method.av`

```avra
let xs = [1, 2, 3]
println("${xs.any(it > 2)} ${xs.all(it > 0)}")
```

## `catchall.av`

```avra
enum Role { Owner, Editor, Viewer }
fn writes(r: Role) -> bool {
    match r {
        .Owner -> true
        .Editor -> true
        _ -> false
    }
}
println("${writes(.Viewer)}")
```

## `missing_arm.av`

```avra
enum Role { Owner, Editor, Viewer, Commenter }
fn writes(r: Role) -> bool {
    match r {
        .Owner or .Editor -> true
        .Viewer -> false
    }
}
println("${writes(.Viewer)}")
```

## `rest_arm.av`

```avra
enum Role { Owner, Editor, Viewer }
fn writes(r: Role) -> bool {
    match r {
        .Owner -> true
        rest -> false
    }
}
println("${writes(.Viewer)}")
```

## `generic_trait.av`

```avra
enum BoardRole { Owner, Editor, Viewer }
type Member<R> = { who: int, role: R }
trait Policy<R> {
    fn reads(m: Member<R>) -> bool
}
type Card = { id: int = 0, board: int, author: int, title: string }
impl Policy<BoardRole> for Card {
    fn reads(m: Member<BoardRole>) -> bool { true }
}
let c = Card { board: 1, author: 7, title: "a" }
println("${c.reads(Member { who: 7, role: BoardRole.Viewer })}")
```

## `generic_policy.av`

```avra
enum BoardRole { Owner, Editor, Viewer }
type Seat = { who: int, role: BoardRole }
trait Policy {
    fn reads(m: Seat) -> bool
}
type Card = { id: int = 0, author: int }
impl Policy for Card { fn reads(m: Seat) -> bool { self.author == m.who } }
fn visible<T: Policy>(m: Seat, rows: List<T>) -> List<T> { rows.filter(it.reads(m)) }
let rows = [Card { author: 1 }, Card { author: 2 }, Card { author: 1 }]
println("${visible(Seat { who: 1, role: .Viewer }, rows).length}")
```

## `self_trait.av`

```avra
enum BoardRole { Owner, Editor, Viewer }
type Seat = { who: int, role: BoardRole }
trait Policy {
    fn writes(m: Seat, next: Self) -> bool
}
type Card = { id: int = 0, author: int }
impl Policy for Card {
    fn writes(m: Seat, next: Self) -> bool { self.author == m.who }
}
println("${Card { author: 1 }.writes(Seat { who: 1, role: .Viewer }, Card { author: 1 })}")
```

## `in_mark.av`

```avra
type Card = { id: int = 0, @in board: int }
println("x")
```

## `refusal.av`

```avra
enum Refusal {
    Unauthenticated
    NotFound
    Forbidden(rule: string)
    Ended
}
fn status(r: Refusal) -> int {
    match r {
        .Unauthenticated or .Ended -> 401
        .NotFound -> 404
        .Forbidden(_) -> 403
    }
}
println("${status(.Forbidden("writes"))} ${status(.NotFound)}")
```

## `bench_rule.av`

```avra
use @std.time.{now_ns}

enum BoardRole { Owner, Editor, Commenter, Viewer }
type Seat = { who: int, role: BoardRole }
type Card = { id: int = 0, board: int, author: int, title: string, done: bool = false }

impl Card {
    fn reads(m: Seat) -> bool { true }
    fn writes(m: Seat) -> bool {
        match m.role {
            .Owner or .Editor -> true
            .Commenter or .Viewer -> self.author == m.who
        }
    }
}

fn role_writes(r: BoardRole) -> bool {
    match r {
        .Owner or .Editor -> true
        .Commenter or .Viewer -> false
    }
}

let n = 1000000
let rows = [Card { id: i, board: i % 10, author: i % 97, title: "t" } for i in 0..n]
let m = Seat { who: 5, role: .Viewer }

let t0 = now_ns()
mut plain = 0
for c in rows { if c.author >= 0 { plain = plain + 1 } }
let t1 = now_ns()
mut ok = 0
for c in rows { if c.writes(m) { ok = ok + 1 } }
let t2 = now_ns()
let hoisted = role_writes(m.role)
mut ok2 = 0
for c in rows { if hoisted || c.author == m.who { ok2 = ok2 + 1 } }
let t3 = now_ns()
let readable = rows.filter(it.writes(m))
let t4 = now_ns()
println("rows ${n}: bare loop ${(t1 - t0) / n} ns/row (${plain})")
println("rule per row: ${(t2 - t1) / n} ns/row (${ok})")
println("hoisted role, row test: ${(t3 - t2) / n} ns/row (${ok2})")
println("filter by rule: ${(t4 - t3) / n} ns/row (${readable.length})")
```

## `bench_hot.av`

```avra
use @std.time.{now_ns}

enum BoardRole { Owner, Editor, Commenter, Viewer }
type Seat = { who: int, role: BoardRole }
type Card = { id: int = 0, board: int, author: int, title: string, done: bool = false }

impl Card {
    fn writes(m: Seat) -> bool {
        match m.role {
            .Owner or .Editor -> true
            .Commenter or .Viewer -> self.author == m.who
        }
    }
}

let rows = [Card { id: i, board: i % 10, author: i % 97, title: "t" } for i in 0..1000]
let seats = [Seat { who: 5, role: .Viewer }, Seat { who: 5, role: .Editor }]
let reps = 2000
let t0 = now_ns()
mut plain = 0
for r in 0..reps { for c in rows { if c.author == 5 { plain = plain + 1 } } }
let t1 = now_ns()
mut ok = 0
for r in 0..reps { for c in rows { if c.writes(seats[r % 2]) { ok = ok + 1 } } }
let t2 = now_ns()
let n = reps * 1000
println("hot, ${n} checks: field compare ${(t1 - t0) * 10 / n} dns/row (${plain}), rule ${(t2 - t1) * 10 / n} dns/row (${ok})")
```

## `bench_door.av`

```avra
use @std.time.{now_ns}
use @std.http_session.{Signer, Session}

type Seat = { who: int, role: int }

let s = Signer { key: "0123456789abcdef0123456789abcdef".bytes() }
let session = Session { signer: s, max_age: 3600 }
let cookie = session.issued("sid:Zm9vYmFyYmF6cXV4", 100).value
let n = 100000
let t0 = now_ns()
mut opened = 0
for i in 0..n { if session.opened(cookie, 200) != null { opened = opened + 1 } }
let t1 = now_ns()
mut members: Map<string, Seat> = {}
for i in 0..10000 { members.set("${i % 100}:${i}", Seat { who: i, role: i % 4 }) }
let t2 = now_ns()
mut found = 0
for i in 0..n { if members.get("${i % 100}:${i % 10000}") != null { found = found + 1 } }
let t3 = now_ns()
println("signed session opened: ${(t1 - t0) / n} ns each (${opened})")
println("membership map probe, key built: ${(t3 - t2) / n} ns each (${found} of ${n})")
```

## `bench_row.av`

```avra
use @std.time.{now_ns}
use @std.sqlite.open.{Db}

fn run(db: Db) -> string {
    let _ = db.exec("CREATE TABLE session (id INTEGER PRIMARY KEY, actor INTEGER, idle_until INTEGER)")
    let _ = db.exec("CREATE TABLE member (share INTEGER, who INTEGER, role INTEGER, PRIMARY KEY (share, who))")
    let _ = db.exec("WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM c WHERE i < 100000) INSERT INTO session SELECT i, i % 5000, 9999999999 FROM c")
    let _ = db.exec("WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM c WHERE i < 100000) INSERT INTO member SELECT i % 1000, i, i % 4 FROM c")
    let s? = match db.prepare("SELECT actor FROM session WHERE id = ? AND idle_until > ?") { .Ok(s) -> s, .Err(_) -> null } else { return "prepare failed" }
    let m? = match db.prepare("SELECT role FROM member WHERE share = ? AND who = ?") { .Ok(m) -> m, .Err(_) -> null } else { return "prepare failed" }
    let n = 100000
    let t0 = now_ns()
    mut found = 0
    for i in 0..n {
        let _ = s.reset()
        let _ = s.bind_int(1, (i * 7919) % 100000 + 1)
        let _ = s.bind_int(2, 1000)
        if s.step() catch false { found = found + 1 }
    }
    let t1 = now_ns()
    mut seats = 0
    for i in 0..n {
        let w = (i * 7919) % 100000 + 1
        let _ = m.reset()
        let _ = m.bind_int(1, w % 1000)
        let _ = m.bind_int(2, w)
        if m.step() catch false { seats = seats + 1 }
    }
    let t2 = now_ns()
    "session row by id: ${(t1 - t0) / n} ns (${found} of ${n}); seat by (share, who): ${(t2 - t1) / n} ns (${seats} of ${n})"
}

match Db.memory() {
    .Ok(db) -> println(run(db)),
    .Err(_) -> println("no db"),
}
```

## `actors.av`

```avra
export enum ActorKind { User, Service, Agent, Anonymous }
export type Actor = { id: int, kind: ActorKind }
enum BoardRole { Owner, Editor, Commenter, Viewer }
type Seat<R> = { who: int, role: R }
type BoardMember = { share: int, who: int, role: BoardRole }
type Card = { id: int = 0, author: int }

impl Card {
    fn writes(m: Seat<BoardRole>) -> bool {
        match m.role {
            .Owner or .Editor -> true
            .Commenter or .Viewer -> self.author == m.who
        }
    }
}

fn seat(rows: List<BoardMember>, p: Actor, share: int) -> Seat<BoardRole>? {
    let row? = rows.find(it.share == share && it.who == p.id) else { return null }
    Seat { who: p.id, role: row.role }
}

let alice = Actor { id: 1, kind: .User }
let ingest = Actor { id: 2, kind: .Service }
let triage = Actor { id: 3, kind: .Agent }
mut rows = [BoardMember { share: 9, who: 1, role: .Owner }]
let before = seat(rows, ingest, 9) == null
rows.push(BoardMember { share: 9, who: 2, role: .Editor })
rows.push(BoardMember { share: 9, who: 3, role: .Commenter })
let c = Card { author: 1 }
println("ingest before grant: ${if before { "none" } else { "seat" }}")
println("ingest writes: ${c.writes(seat(rows, ingest, 9)!)}, triage writes alice's card: ${c.writes(seat(rows, triage, 9)!)}")
rows = rows.filter(it.who != 2)
println("ingest after revoke: ${if seat(rows, ingest, 9) == null { "none" } else { "seat" }}")
```

## `named_in_rule.av`

```avra
enum BoardRole { Owner, Viewer }
type Seat<R> = { who: int, role: R }
const ingest_service: int = 2
type Card = { id: int = 0, author: int }
impl Card {
    fn writes(m: Seat<BoardRole>) -> bool {
        match m.role {
            .Owner -> true
            .Viewer -> m.who == ingest_service
        }
    }
}
println("${Card { author: 1 }.writes(Seat { who: 2, role: BoardRole.Viewer })}")
```

## v2: the policy table

### `policy_table_generic.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }

/// What a cell grants: every row, no row, or the rows the seat's actor owns.
enum Allow { Yes, No, Own }

type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }

type Seat<R> = { who: int, role: R }

type Card = { id: int = 0, board: int, author: int, title: string }

const card_policy: List<Permit<BoardRole>> = table<Permit<BoardRole>> {
    role       | reads | creates | writes | removes
    .Owner     | .Yes  | .Yes    | .Yes   | .Yes
    .Editor    | .Yes  | .Yes    | .Yes   | .Own
    .Commenter | .Yes  | .Own    | .Own   | .Own
    .Viewer    | .Yes  | .No     | .No    | .No
}

fn allows(a: Allow, owner: int, who: int) -> bool {
    match a {
        .Yes -> true
        .No -> false
        .Own -> owner == who
    }
}

fn permit_of(m: Seat<BoardRole>) -> Permit<BoardRole>? { card_policy.find(it.role == m.role) }

impl Card {
    fn removes(m: Seat<BoardRole>) -> bool {
        let p? = permit_of(m) else { return false }
        allows(p.removes, self.author, m.who)
    }
}

let c = Card { board: 1, author: 7, title: "a" }
println("editor removes own: ${c.removes(Seat { who: 7, role: BoardRole.Editor })}, editor removes other's: ${c.removes(Seat { who: 8, role: BoardRole.Editor })}, viewer: ${c.removes(Seat { who: 7, role: BoardRole.Viewer })}")
println("rows: ${card_policy.length}")
```

### `policy_table.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }

/// What a cell grants: every row, no row, or the rows the seat's actor owns.
enum Allow { Yes, No, Own }

type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }

type Seat<R> = { who: int, role: R }

type Card = { id: int = 0, board: int, author: int, title: string }

alias BoardPermit = Permit<BoardRole>

const card_policy: List<BoardPermit> = table<BoardPermit> {
    role       | reads | creates | writes | removes
    .Owner     | .Yes  | .Yes    | .Yes   | .Yes
    .Editor    | .Yes  | .Yes    | .Yes   | .Own
    .Commenter | .Yes  | .Own    | .Own   | .Own
    .Viewer    | .Yes  | .No     | .No    | .No
}

fn allows(a: Allow, owner: int, who: int) -> bool {
    match a {
        .Yes -> true
        .No -> false
        .Own -> owner == who
    }
}

fn permit_of(m: Seat<BoardRole>) -> Permit<BoardRole>? { card_policy.find(it.role == m.role) }

impl Card {
    fn removes(m: Seat<BoardRole>) -> bool {
        let p? = permit_of(m) else { return false }
        allows(p.removes, self.author, m.who)
    }
}

let c = Card { board: 1, author: 7, title: "a" }
println("editor removes own: ${c.removes(Seat { who: 7, role: BoardRole.Editor })}, editor removes other's: ${c.removes(Seat { who: 8, role: BoardRole.Editor })}, viewer: ${c.removes(Seat { who: 7, role: BoardRole.Viewer })}")
println("rows: ${card_policy.length}")
```

### `policy_table_holes.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }

/// What a cell grants: every row, no row, or the rows the seat's actor owns.
enum Allow { Yes, No, Own }

type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }

type Seat<R> = { who: int, role: R }

type Card = { id: int = 0, board: int, author: int, title: string }

alias BoardPermit = Permit<BoardRole>

const card_policy: List<BoardPermit> = table<BoardPermit> {
    role       | reads | creates | writes | removes
    .Owner     | .Yes  | .Yes    | .Yes   | .Yes
    .Editor    | .Yes  | .Yes    | .Yes   | .Own
    .Editor    | .No   | .No     | .No    | .No
}

fn allows(a: Allow, owner: int, who: int) -> bool {
    match a {
        .Yes -> true
        .No -> false
        .Own -> owner == who
    }
}

fn permit_of(m: Seat<BoardRole>) -> Permit<BoardRole>? { card_policy.find(it.role == m.role) }

impl Card {
    fn removes(m: Seat<BoardRole>) -> bool {
        let p? = permit_of(m) else { return false }
        allows(p.removes, self.author, m.who)
    }
}

let c = Card { board: 1, author: 7, title: "a" }
println("editor removes own: ${c.removes(Seat { who: 7, role: BoardRole.Editor })}, editor removes other's: ${c.removes(Seat { who: 8, role: BoardRole.Editor })}, viewer: ${c.removes(Seat { who: 7, role: BoardRole.Viewer })}")
println("rows: ${card_policy.length}")
```

### `table_by.av`

```avra
enum R { A, B }
type Row = { role: R, ok: bool }
const rows: List<Row> = table<Row> by role {
    role | ok
    .A   | true
}
println("${rows.length}")
```

### `policy_match.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }
enum Allow { Yes, No, Own }
type Permit = { reads: Allow, creates: Allow, writes: Allow, removes: Allow }
type Seat<R> = { who: int, role: R }
type Card = { id: int = 0, author: int }

fn card_policy(r: BoardRole) -> Permit {
    match r {
        .Owner -> Permit { reads: .Yes, creates: .Yes, writes: .Yes, removes: .Yes }
        .Editor -> Permit { reads: .Yes, creates: .Yes, writes: .Yes, removes: .Own }
        .Commenter -> Permit { reads: .Yes, creates: .Own, writes: .Own, removes: .Own }
        .Viewer -> Permit { reads: .Yes, creates: .No, writes: .No, removes: .No }
    }
}
println("${card_policy(.Editor).removes == Allow.Own}")
```

### `policy_match_missing.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }
enum Allow { Yes, No, Own }
type Permit = { reads: Allow, creates: Allow, writes: Allow, removes: Allow }
type Seat<R> = { who: int, role: R }
type Card = { id: int = 0, author: int }

fn card_policy(r: BoardRole) -> Permit {
    match r {
        .Owner -> Permit { reads: .Yes, creates: .Yes, writes: .Yes, removes: .Yes }
        .Editor -> Permit { reads: .Yes, creates: .Yes, writes: .Yes, removes: .Own }
        .Commenter -> Permit { reads: .Yes, creates: .Own, writes: .Own, removes: .Own }

    }
}
println("${card_policy(.Editor).removes == Allow.Own}")
```

### `policy_match_dup.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }
enum Allow { Yes, No, Own }
type Permit = { reads: Allow, creates: Allow, writes: Allow, removes: Allow }
type Seat<R> = { who: int, role: R }
type Card = { id: int = 0, author: int }

fn card_policy(r: BoardRole) -> Permit {
    match r {
        .Owner -> Permit { reads: .Yes, creates: .Yes, writes: .Yes, removes: .Yes }
        .Editor -> Permit { reads: .Yes, creates: .Yes, writes: .Yes, removes: .Own }
        .Commenter -> Permit { reads: .Yes, creates: .Own, writes: .Own, removes: .Own }
        .Editor -> Permit { reads: .Yes, creates: .No, writes: .No, removes: .No }
    }
}
println("${card_policy(.Editor).removes == Allow.Own}")
```

### `policy_lib.av`

```avra
// the library half: generic, plain Avra
enum Allow { Yes, No, Own, Ask }
type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }
type Seat<R> = { who: int, role: R }

trait Policy<R> {
    fn permit(r: R) -> Permit<R>?
    fn owner() -> int
    fn writes_asked(m: Seat<R>, next: Self) -> bool
}

fn allows(a: Allow, owner: int, who: int, asked: fn() -> bool) -> bool {
    match a {
        .Yes -> true
        .No -> false
        .Own -> owner == who
        .Ask -> asked()
    }
}

fn may_write<R, T: Policy<R>>(row: T, m: Seat<R>, next: T) -> bool {
    let p? = row.permit(m.role) else { return false }
    allows(p.writes, row.owner(), m.who, () -> row.writes_asked(m, next)) && (p.writes != Allow.Own || next.owner() == row.owner())
}

// the author's half
enum BoardRole { Owner, Editor, Commenter, Viewer }
alias BoardPermit = Permit<BoardRole>

const card_policy: List<BoardPermit> = table<BoardPermit> {
    role       | reads | creates | writes | removes
    .Owner     | .Yes  | .Yes    | .Yes   | .Yes
    .Editor    | .Yes  | .Yes    | .Yes   | .Own
    .Commenter | .Yes  | .Own    | .Ask   | .Own
    .Viewer    | .Yes  | .No     | .No    | .No
}

type Card = { id: int = 0, author: int, title: string, done: bool = false }

// what `@policy(card_policy)` and `@owner` would generate
impl Policy<BoardRole> for Card {
    fn permit(r: BoardRole) -> BoardPermit? { card_policy.find(it.role == r) }
    fn owner() -> int { self.author }
    // the escape hatch, written by hand: a commenter edits their own card while it is open
    fn writes_asked(m: Seat<BoardRole>, next: Card) -> bool { self.author == m.who && !self.done }
}

let open = Card { author: 7, title: "a" }
let shut = open with { done: true }
let commenter = Seat { who: 7, role: BoardRole.Commenter }
println("commenter edits own open card: ${may_write(open, commenter, open with { title: "b" })}, own done card: ${may_write(shut, commenter, shut with { title: "b" })}")
println("editor edits any: ${may_write(open, Seat { who: 9, role: BoardRole.Editor }, open with { title: "b" })}, viewer: ${may_write(open, Seat { who: 7, role: BoardRole.Viewer }, open with { title: "b" })}")
```

### `policy_fold.av`

```avra
use @std.db.scope.{Where, scope_text}
use @std.sqlite.{SqlValue}

enum Allow { Yes, No, Own }

/// What a `reads` cell becomes in the query, for one seat.
enum Folded {
    Every
    Nothing
    Held(w: Where)
}

fn folded(a: Allow, owner_column: string, who: int) -> Folded {
    match a {
        .Yes -> .Every
        .No -> .Nothing
        .Own -> .Held(Where { column: owner_column, op: .Eq, value: SqlValue.Int(who) })
    }
}

fn sql(f: Folded) -> string {
    match f {
        .Every -> "SELECT * FROM card WHERE board = ?"
        .Nothing -> "(no query: the seat reads no row)"
        .Held(w) -> "SELECT * FROM card WHERE board = ?${scope_text(w)}"
    }
}

println(sql(folded(.Yes, "author", 7)))
println(sql(folded(.Own, "author", 7)))
println(sql(folded(.No, "author", 7)))
```

### `bench_table.av`

```avra
use @std.time.{now_ns}

enum BoardRole { Owner, Editor, Commenter, Viewer }
enum Allow { Yes, No, Own }
type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }
alias BoardPermit = Permit<BoardRole>
type Seat = { who: int, role: BoardRole }
type Card = { id: int = 0, author: int }

const card_policy: List<BoardPermit> = table<BoardPermit> {
    role       | reads | creates | writes | removes
    .Owner     | .Yes  | .Yes    | .Yes   | .Yes
    .Editor    | .Yes  | .Yes    | .Yes   | .Own
    .Commenter | .Yes  | .Own    | .Own   | .Own
    .Viewer    | .Yes  | .No     | .No    | .No
}

fn allows(a: Allow, owner: int, who: int) -> bool {
    match a {
        .Yes -> true
        .No -> false
        .Own -> owner == who
    }
}

impl Card {
    fn removes_by_match(m: Seat) -> bool {
        match m.role {
            .Owner -> true
            .Editor or .Commenter -> self.author == m.who
            .Viewer -> false
        }
    }
    fn removes_by_table(m: Seat) -> bool {
        let p? = card_policy.find(it.role == m.role) else { return false }
        allows(p.removes, self.author, m.who)
    }
}

let rows = [Card { id: i, author: i % 97 } for i in 0..1000]
let seats = [Seat { who: 5, role: .Commenter }, Seat { who: 5, role: .Viewer }]
let reps = 2000
let n = reps * 1000
let t0 = now_ns()
mut a = 0
for r in 0..reps { for c in rows { if c.removes_by_match(seats[r % 2]) { a = a + 1 } } }
let t1 = now_ns()
mut b = 0
for r in 0..reps { for c in rows { if c.removes_by_table(seats[r % 2]) { b = b + 1 } } }
let t2 = now_ns()
let m = seats[0]
let held = card_policy.find(it.role == m.role)!.removes
mut d = 0
for r in 0..reps { for c in rows { if allows(held, c.author, m.who) { d = d + 1 } } }
let t3 = now_ns()
println("hot, ${n} checks: match ${(t1 - t0) * 10 / n} dns (${a}), table per check ${(t2 - t1) * 10 / n} dns (${b}), table cell hoisted ${(t3 - t2) * 10 / n} dns (${d})")
```

### `policy_derive` (a two-file package: `src/policy/policy.av`, then `src/main.av`)

```avra
use @std.meta.{Type, Diagnostic, refuse_as_at, type_named}

export enum Allow { Yes, No, Own }

export type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }

/// `@policy(rows)` on a row type: every role of the rows' enum appears exactly once.
export fn policy<R>(t: Type, rows: List<Permit<R>>) -> List<Diagnostic> {
    let named = ["${r.role}" for r in rows]
    [refuse_as_at("share.policy_role", t.at, "`${t.name}`'s policy has ${rows.length} rows", null) for _x in [1] if rows.length != 4]
}
```

```avra
use policy.{Allow, Permit, policy}

enum BoardRole { Owner, Editor, Commenter, Viewer }

alias BoardPermit = Permit<BoardRole>

const card_policy: List<BoardPermit> = table<BoardPermit> {
    role       | reads | creates | writes | removes
    .Owner     | .Yes  | .Yes    | .Yes   | .Yes
    .Editor    | .Yes  | .Yes    | .Yes   | .Own
    .Viewer    | .Yes  | .No     | .No    | .No
}

@policy(card_policy)
type Card = { id: int = 0, author: int }

println("${card_policy.length}")
```

## v2: the `policy` block and its spelling today

### `owner_form.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }
type Card = { id: int = 0, author: int }

policy Card for BoardRole {
    owner: author
    role       | reads | creates | writes | removes
    .Owner     | yes   | yes     | yes    | yes
    .Editor    | yes   | yes     | yes    | own
    .Commenter | yes   | own     | own    | own
    .Viewer    | yes   | no      | no     | no
}
println("x")
```

### `semicolon.av`

```avra
type P = { a: int }
let p = P { a: 1 }; println("x")
```

### `comp_body.av`

```avra
use @std.meta.{Code}
enum BoardRole { Owner, Editor, Commenter, Viewer }
type Card = { id: int = 0, author: int }

component policy(over: Code) {
    body: Code
    fn expand() -> Code { quote { 1 } }
}

policy Card {
    owner: author
    role       | reads | creates | writes | removes
    .Owner     | yes   | yes     | yes    | yes
}
println("x")
```

### `comp_head.av`

```avra
use @std.meta.{Code}
type Card = { id: int = 0, author: int }

component policy(over: Code) {
    body: Code
    fn expand() -> Code { quote { 1 } }
}

policy Card {
    println("in body")
}
println("x")
```

### `comp_named.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }
enum Allow { Yes, No, Own }
const yes: Allow = Allow.Yes
const no: Allow = Allow.No
const own: Allow = Allow.Own
type Permit = { role: BoardRole, reads: Allow, creates: Allow, writes: Allow, removes: Allow }
type Card = { id: int = 0, author: int }

component policy {
    owner: fn(Card) -> int
    rows: List<Permit> = []
}

policy card_policy {
    owner: (c: Card) -> c.author
    rows: table<Permit> {
        role       | reads | creates | writes | removes
        .Owner     | yes   | yes     | yes    | yes
        .Editor    | yes   | yes     | yes    | own
        .Commenter | yes   | own     | own    | own
        .Viewer    | yes   | no      | no     | no
    }
}

println("${card_policy.rows.length} ${(card_policy.owner)(Card { author: 7 })} ${card_policy.rows[1].removes == own}")
```

### `comp_generic.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }
enum Allow { Yes, No, Own }
const yes: Allow = Allow.Yes
const no: Allow = Allow.No
const own: Allow = Allow.Own
type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }
alias BoardPermit = Permit<BoardRole>
type Card = { id: int = 0, author: int }

component policy<T, R> {
    owner: fn(T) -> int
    rows: List<Permit<R>> = []
}

policy card_policy {
    owner: (c: Card) -> c.author
    rows: table<BoardPermit> {
        role       | reads | creates | writes | removes
        .Owner     | yes   | yes     | yes    | yes
        .Viewer    | yes   | no      | no     | no
    }
}
println("${card_policy.rows.length}")
```

### `comp_generic_q.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }
enum Allow { Yes, No, Own }
const yes: Allow = Allow.Yes
const no: Allow = Allow.No
const own: Allow = Allow.Own
type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }
alias BoardPermit = Permit<BoardRole>
type Card = { id: int = 0, author: int }

component policy<T, R> {
    owner: fn(T) -> int
    rows: List<Permit<R>> = []
}

policy card_policy {
    owner: (c: Card) -> c.author
    rows: table<BoardPermit> {
        role       | reads | creates | writes | removes
        BoardRole.Owner | yes   | yes     | yes    | yes
        BoardRole.Viewer | yes   | no      | no     | no
    }
}
println("${card_policy.rows.length}")
```

### `lower_cells.av`

```avra
enum BoardRole { Owner, Viewer }
enum Allow { Yes, No, Own }
const yes: Allow = Allow.Yes
const no: Allow = Allow.No
const own: Allow = Allow.Own
type Permit = { role: BoardRole, reads: Allow, writes: Allow }
const card_policy: List<Permit> = table<Permit> {
    role    | reads | writes
    .Owner  | yes   | own
    .Viewer | yes   | no
}
println("${card_policy[0].writes == own}")
```

### `trait_default.av`

```avra
enum BoardRole { Owner, Viewer }
type Seat = { who: int, role: BoardRole }
trait Policy {
    fn reads(m: Seat) -> bool { true }
    fn writes(m: Seat) -> bool { false }
}
type Card = { id: int = 0, author: int }
impl Policy for Card {
    fn writes(m: Seat) -> bool { self.author == m.who }
}
let c = Card { author: 1 }
println("${c.reads(Seat { who: 2, role: .Viewer })} ${c.writes(Seat { who: 1, role: .Viewer })}")
```

### `per_verb.av`

```avra
// library half
enum Allow { Yes, No, Own }
const yes: Allow = Allow.Yes
const no: Allow = Allow.No
const own: Allow = Allow.Own
type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }
type Seat<R> = { who: int, role: R, permit: Permit<R> }

fn allows(a: Allow, owner: int, who: int) -> bool {
    match a {
        .Yes -> true
        .No -> false
        .Own -> owner == who
    }
}

trait Policy<R> {
    fn owner() -> int
    fn reads(m: Seat<R>) -> bool { allows(m.permit.reads, self.owner(), m.who) }
    fn removes(m: Seat<R>) -> bool { allows(m.permit.removes, self.owner(), m.who) }
}

// author half
enum BoardRole { Owner, Editor, Commenter, Viewer }
alias BoardPermit = Permit<BoardRole>
type Card = { id: int = 0, author: int, done: bool = false }

const card_table: List<BoardPermit> = table<BoardPermit> {
    role       | reads | creates | writes | removes
    .Owner     | yes   | yes     | yes    | yes
    .Editor    | yes   | yes     | yes    | own
    .Commenter | yes   | own     | own    | own
    .Viewer    | yes   | no      | no     | no
}

impl Policy<BoardRole> for Card {
    fn owner() -> int { self.author }
    // the per-verb hatch: removes is the table's, except nobody removes a done card but an owner
    fn removes(m: Seat<BoardRole>) -> bool {
        match m.role {
            .Owner -> true
            .Editor or .Commenter or .Viewer -> !self.done && allows(m.permit.removes, self.author, m.who)
        }
    }
}

fn seat(who: int, r: BoardRole) -> Seat<BoardRole> { Seat { who: who, role: r, permit: card_table.find(it.role == r)! } }

let open = Card { author: 7 }
let shut = open with { done: true }
println("viewer reads: ${open.reads(seat(7, .Viewer))}, editor removes own open: ${open.removes(seat(7, .Editor))}, own done: ${shut.removes(seat(7, .Editor))}, owner removes done: ${shut.removes(seat(1, .Owner))}")
```

### `lib_half.av`

```avra
enum Allow { Yes, No, Own }
const yes: Allow = Allow.Yes
const no: Allow = Allow.No
const own: Allow = Allow.Own

impl Allow {
    fn allows(owner: int, who: int) -> bool {
        match self {
            .Yes -> true
            .No -> false
            .Own -> owner == who
        }
    }
}

type Permit<R> = { role: R, reads: Allow, creates: Allow, writes: Allow, removes: Allow }
type Seat<R> = { who: int, role: R, share: int = 0, version: int = 0, permit: Permit<R> }

trait Policy<R> {
    fn owner() -> int
    fn reads(m: Seat<R>) -> bool { m.permit.reads.allows(self.owner(), m.who) }
    fn creates(m: Seat<R>) -> bool { m.permit.creates.allows(self.owner(), m.who) }
    fn writes(m: Seat<R>, next: Self) -> bool { m.permit.writes.allows(self.owner(), m.who) && next.owner() == self.owner() }
    fn removes(m: Seat<R>) -> bool { m.permit.removes.allows(self.owner(), m.who) }
}

enum BoardRole { Owner, Editor, Commenter, Viewer }
alias BoardPermit = Permit<BoardRole>
type Card = { id: int = 0, author: int, done: bool = false }

const card_policy: List<BoardPermit> = table<BoardPermit> {
    role       | reads | creates | writes | removes
    .Owner     | yes   | yes     | yes    | yes
    .Editor    | yes   | yes     | yes    | own
    .Commenter | yes   | own     | own    | own
    .Viewer    | yes   | no      | no     | no
}

impl Policy<BoardRole> for Card {
    fn owner() -> int { self.author }
    fn removes(m: Seat<BoardRole>) -> bool {
        match m.role {
            .Owner -> true
            .Editor or .Commenter or .Viewer -> !self.done && m.permit.removes.allows(self.author, m.who)
        }
    }
}

fn seat(who: int, r: BoardRole) -> Seat<BoardRole> { Seat { who: who, role: r, permit: card_policy.find(it.role == r)! } }

let c = Card { author: 7 }
println("commenter writes own: ${c.writes(seat(7, .Commenter), c with { done: true })}, steals it: ${c.writes(seat(7, .Commenter), c with { author: 8 })}, viewer writes: ${c.writes(seat(7, .Viewer), c)}")
println("editor removes own open: ${c.removes(seat(7, .Editor))}, own done: ${(c with { done: true }).removes(seat(7, .Editor))}, viewer reads: ${c.reads(seat(9, .Viewer))}")
```

## v2 (owner's requirements, 2026-11-28): the app, pluggable identity, the differential gate

### `app.av`

```avra
// ── @std/share's half ──
enum Allow { Yes, No, Own }
const yes: Allow = Allow.Yes
const no: Allow = Allow.No
const own: Allow = Allow.Own

impl Allow {
    /// `own` never matches actor 0: an unnamed visitor owns nothing.
    fn allows(owner: int, who: int) -> bool {
        match self {
            .Yes -> true
            .No -> false
            .Own -> who != 0 && owner == who
        }
    }
}

type Permit<R> = { role: R, read: Allow, create: Allow, update: Allow, delete: Allow }
type Membership<R> = { who: int, role: R, permit: Permit<R> }
type Assign<R> = { by: R, may_assign: List<R> }

trait Policy<R> {
    fn owner() -> int
    fn read(m: Membership<R>) -> bool { m.permit.read.allows(self.owner(), m.who) }
    fn create(m: Membership<R>) -> bool { m.permit.create.allows(self.owner(), m.who) }
    fn update(m: Membership<R>, next: Self) -> bool { m.permit.update.allows(self.owner(), m.who) }
    fn delete(m: Membership<R>) -> bool { m.permit.delete.allows(self.owner(), m.who) }
}

/// A member changes another's role only if it may assign both the role held and the role given.
fn may_change<R>(assigns: List<Assign<R>>, by: R, current: R, next: R) -> bool {
    let row? = assigns.find(it.by == by) else { return false }
    row.may_assign.contains(current) && row.may_assign.contains(next)
}

// ── the app ──
enum BoardRole { Owner, Editor, Commenter, Viewer }
alias BoardPermit = Permit<BoardRole>
alias BoardAssign = Assign<BoardRole>

const card_policy: List<BoardPermit> = table<BoardPermit> {
    role       | read | create | update | delete
    .Owner     | yes  | yes    | yes    | yes
    .Editor    | yes  | yes    | yes    | own
    .Commenter | yes  | own    | own    | own
    .Viewer    | yes  | no     | no     | no
}

const board_assigns: List<BoardAssign> = table<BoardAssign> {
    by         | may_assign
    .Owner     | [.Owner, .Editor, .Commenter, .Viewer]
    .Editor    | [.Editor, .Commenter, .Viewer]
    .Commenter | []
    .Viewer    | []
}

type Card = { id: int = 0, board: int, author: int, title: string, done: bool = false }

impl Policy<BoardRole> for Card {
    fn owner() -> int { self.author }
    fn delete(m: Membership<BoardRole>) -> bool {
        match m.role {
            .Owner -> true
            .Editor or .Commenter or .Viewer -> !self.done && m.permit.delete.allows(self.author, m.who)
        }
    }
}

fn member(who: int, r: BoardRole) -> Membership<BoardRole> { Membership { who: who, role: r, permit: card_policy.find(it.role == r)! } }

let c = Card { board: 1, author: 7, title: "a" }
let anon_card = Card { board: 1, author: 0, title: "made before any owner" }
println("editor deletes own: ${c.delete(member(7, .Editor))}, another's: ${c.delete(member(8, .Editor))}, viewer updates: ${c.update(member(7, .Viewer), c)}")
println("anonymous (who 0) as commenter updates an owner-0 row: ${anon_card.update(member(0, .Commenter), anon_card)}")
println("editor demotes owner to viewer: ${may_change(board_assigns, .Editor, .Owner, .Viewer)}, editor makes commenter an editor: ${may_change(board_assigns, .Editor, .Commenter, .Editor)}, editor promotes to owner: ${may_change(board_assigns, .Editor, .Viewer, .Owner)}")
```

### `app2.av`

```avra
// ── @std/share's half ──
enum Allow { Yes, No, Own }
const yes: Allow = Allow.Yes
const no: Allow = Allow.No
const own: Allow = Allow.Own

impl Allow {
    /// `own` never matches actor 0: an unnamed visitor owns nothing.
    fn allows(owner: int, who: int) -> bool {
        match self {
            .Yes -> true
            .No -> false
            .Own -> who != 0 && owner == who
        }
    }
}

type Permit<R> = { role: R, read: Allow, create: Allow, update: Allow, delete: Allow }
type Membership<R> = { who: int, role: R, permit: Permit<R> }
type Assign<R> = { by: R, may_assign: List<R> }

trait Policy<R> {
    fn owner() -> int
    fn read(m: Membership<R>) -> bool { m.permit.read.allows(self.owner(), m.who) }
    fn create(m: Membership<R>) -> bool { m.permit.create.allows(self.owner(), m.who) }
    fn update(m: Membership<R>, next: Self) -> bool { m.permit.update.allows(self.owner(), m.who) }
    fn delete(m: Membership<R>) -> bool { m.permit.delete.allows(self.owner(), m.who) }
}


// ── the app ──
enum BoardRole { Owner, Editor, Commenter, Viewer }
alias BoardPermit = Permit<BoardRole>
alias BoardAssign = Assign<BoardRole>

const card_policy: List<BoardPermit> = table<BoardPermit> {
    role       | read | create | update | delete
    .Owner     | yes  | yes    | yes    | yes
    .Editor    | yes  | yes    | yes    | own
    .Commenter | yes  | own    | own    | own
    .Viewer    | yes  | no     | no     | no
}

const board_assigns: List<BoardAssign> = table<BoardAssign> {
    by         | may_assign
    .Owner     | [.Owner, .Editor, .Commenter, .Viewer]
    .Editor    | [.Editor, .Commenter, .Viewer]
    .Commenter | []
    .Viewer    | []
}

/// What `@share(BoardRole)` generates: a concrete check, since `==` over a type parameter is refused.
fn may_change(by: BoardRole, current: BoardRole, next: BoardRole) -> bool {
    let row? = board_assigns.find(it.by == by) else { return false }
    row.may_assign.contains(current) && row.may_assign.contains(next)
}

type Card = { id: int = 0, board: int, author: int, title: string, done: bool = false }

impl Policy<BoardRole> for Card {
    fn owner() -> int { self.author }
    fn delete(m: Membership<BoardRole>) -> bool {
        match m.role {
            .Owner -> true
            .Editor or .Commenter or .Viewer -> !self.done && m.permit.delete.allows(self.author, m.who)
        }
    }
}

fn member(who: int, r: BoardRole) -> Membership<BoardRole> { Membership { who: who, role: r, permit: card_policy.find(it.role == r)! } }

let c = Card { board: 1, author: 7, title: "a" }
let anon_card = Card { board: 1, author: 0, title: "made before any owner" }
println("editor deletes own: ${c.delete(member(7, .Editor))}, another's: ${c.delete(member(8, .Editor))}, viewer updates: ${c.update(member(7, .Viewer), c)}")
println("anonymous (who 0) as commenter updates an owner-0 row: ${anon_card.update(member(0, .Commenter), anon_card)}")
println("editor demotes owner to viewer: ${may_change(.Editor, .Owner, .Viewer)}, editor makes commenter an editor: ${may_change(.Editor, .Commenter, .Editor)}, editor promotes to owner: ${may_change(.Editor, .Viewer, .Owner)}")
```

### `plug.av`

```avra
enum Kind { User, Service, Agent, Anonymous }
type Actor = { id: int, kind: Kind }

/// What a provider proves, or why not.
enum AuthError { Unauthenticated, SessionExpired, NotFound, Forbidden(verb: string), Gone, Conflict }

/// What a request carries that a provider may read.
type Presented = { header: string?, cookie: string?, form: Map<string, string> }

trait IdentityProvider {
    fn name() -> string
    fn proven(p: Presented) -> Result<Actor, AuthError>
}

trait SessionStore {
    fn opened(id: string, now: int) -> Actor?
    fn ended(id: string) -> bool
}

trait MembershipSource {
    fn role_of(share: int, who: int) -> int?
}

type Password = { users: Map<string, int> }
impl IdentityProvider for Password {
    fn name() -> string { "password" }
    fn proven(p: Presented) -> Result<Actor, AuthError> {
        let user? = p.form.get("user") else { return .Err(.Unauthenticated) }
        let id? = self.users.get(user) else { return .Err(.Unauthenticated) }
        .Ok(Actor { id: id, kind: .User })
    }
}

/// A trusted gateway (Cloudflare Access, an ALB) has already proven the caller: read its header.
type Gateway = { header: string }
impl IdentityProvider for Gateway {
    fn name() -> string { "gateway" }
    fn proven(p: Presented) -> Result<Actor, AuthError> {
        let h? = p.header else { return .Err(.Unauthenticated) }
        .Ok(Actor { id: h.length, kind: .User })
    }
}

type MemorySessions = { rows: Map<string, int> }
impl SessionStore for MemorySessions {
    fn opened(id: string, now: int) -> Actor? {
        let who? = self.rows.get(id) else { return null }
        Actor { id: who, kind: .User }
    }
    fn ended(id: string) -> bool { self.rows.has(id) }
}

fn first_proven(providers: List<dyn IdentityProvider>, p: Presented) -> string {
    let hit? = providers.find(it.proven(p) is .Ok) else { return "none" }
    hit.name()
}

let providers: List<dyn IdentityProvider> = [Password { users: { "ada": 7 } }, Gateway { header: "cf-access-jwt-assertion" }]
let sessions: dyn SessionStore = MemorySessions { rows: { "s1": 7 } }
println("form ada: ${first_proven(providers, Presented { header: null, cookie: null, form: { "user": "ada" } })}, gateway header: ${first_proven(providers, Presented { header: "eyJ…", cookie: null, form: {} })}, nothing: ${first_proven(providers, Presented { header: null, cookie: null, form: {} })}")
println("session s1: ${sessions.opened("s1", 0)?.id ?? -1}, s2: ${sessions.opened("s2", 0)?.id ?? -1}")
```

### `marks.av`

```avra
type Card = { id: int = 0, @in board: int, @owner author: int, @server import_key: string = "", title: string }
println("x")
```

### `config.av`

```avra
use @std.meta.{derive}
use @std.validate.{Decode}
use @std.config.{Configured, Secret, env}

@derive(Decode)
type Oidc = { issuer: string, client_id: string, secret: Secret<string> }

@derive(Decode)
component Auth {
    session_store: string = "database"
    membership_source: string = "database"
    google: Oidc? = null
    gateway_header: string? = null

    env "AUTH" { only: {"AUTH__GOOGLE__ISSUER": "https://accounts.google.com", "AUTH__GOOGLE__CLIENT_ID": "abc", "AUTH__GOOGLE__SECRET": "s3cret"} }
}

match Auth.load() {
    .Ok(c) -> println("${c.value.session_store} ${c.value.google?.issuer ?? "-"} ${c.value.gateway_header ?? "no gateway"}"),
    .Err(e) -> println(e.report()),
}
```

### `config_enum.av`

```avra
use @std.meta.{derive}
use @std.validate.{Decode}
use @std.config.{Configured, Secret, env}

@derive(Decode)
enum Store { Database, Redis }

@derive(Decode)
type Oidc = { issuer: string, client_id: string, secret: Secret<string> }

@derive(Decode)
component Auth {
    session_store: Store = Store.Database
    membership_source: string = "database"
    google: Oidc? = null
    gateway_header: string? = null

    env "AUTH" { only: {"AUTH__GOOGLE__ISSUER": "https://accounts.google.com", "AUTH__GOOGLE__CLIENT_ID": "abc", "AUTH__GOOGLE__SECRET": "s3cret", "AUTH__SESSION_STORE": "redis"} }
}

match Auth.load() {
    .Ok(c) -> println("${c.value.session_store is .Redis} ${c.value.google?.issuer ?? "-"} ${c.value.gateway_header ?? "no gateway"}"),
    .Err(e) -> println(e.report()),
}
```

### `fuzz.av`

```avra
use @std.sqlite.open.{Db}

enum Allow { Yes, No, Own }

impl Allow {
    fn allows(owner: int, who: int) -> bool {
        match self {
            .Yes -> true
            .No -> false
            .Own -> who != 0 && owner == who
        }
    }
    /// The same cell as a SQL condition: the fold under test.
    fn clause() -> string {
        match self {
            .Yes -> "1"
            .No -> "0"
            .Own -> "? != 0 AND author = ?"
        }
    }
}

type Row = { author: int }

fn lcg(s: int) -> int { (s * 1103515245 + 12345) % 2147483648 }

fn count_sql(db: Db, a: Allow, who: int) -> int {
    let s? = match db.prepare("SELECT count(*) FROM card WHERE ${a.clause()}") { .Ok(s) -> s, .Err(_) -> null } else { return -1 }
    if a is .Own {
        let _ = s.bind_int(1, who)
        let _ = s.bind_int(2, who)
    }
    let _ = s.step()
    let n = s.int_at(0) catch -1
    let _ = s.finalize()
    n
}

fn run(db: Db) -> string {
    let _ = db.exec("CREATE TABLE card (author INTEGER)")
    mut seed = 42
    mut rows: List<Row> = []
    for i in 0..2000 {
        seed = lcg(seed)
        let author = seed % 12
        rows.push(Row { author: author })
        let _ = db.exec("INSERT INTO card VALUES (${author})")
    }
    mut cases = 0
    mut disagree = 0
    for a in [Allow.Yes, Allow.No, Allow.Own] {
        for who in 0..12 {
            cases = cases + 1
            let avra = rows.filter((r) -> a.allows(r.author, who)).length
            if avra != count_sql(db, a, who) { disagree = disagree + 1 }
        }
    }
    "${cases} cases over ${rows.length} rows, ${disagree} disagree"
}

match Db.memory() {
    .Ok(db) -> println(run(db)),
    .Err(_) -> println("no db"),
}
```

### `fuzz_broken.av`

```avra
use @std.sqlite.open.{Db}

enum Allow { Yes, No, Own }

impl Allow {
    fn allows(owner: int, who: int) -> bool {
        match self {
            .Yes -> true
            .No -> false
            .Own -> who != 0 && owner == who
        }
    }
    /// The same cell as a SQL condition: the fold under test.
    fn clause() -> string {
        match self {
            .Yes -> "1"
            .No -> "0"
            .Own -> "author = ? AND ? = ?"
        }
    }
}

type Row = { author: int }

fn lcg(s: int) -> int { (s * 1103515245 + 12345) % 2147483648 }

fn count_sql(db: Db, a: Allow, who: int) -> int {
    let s? = match db.prepare("SELECT count(*) FROM card WHERE ${a.clause()}") { .Ok(s) -> s, .Err(_) -> null } else { return -1 }
    if a is .Own {
        let _ = s.bind_int(1, who)
        let _ = s.bind_int(2, who)
    }
    let _ = s.step()
    let n = s.int_at(0) catch -1
    let _ = s.finalize()
    n
}

fn run(db: Db) -> string {
    let _ = db.exec("CREATE TABLE card (author INTEGER)")
    mut seed = 42
    mut rows: List<Row> = []
    for i in 0..2000 {
        seed = lcg(seed)
        let author = seed % 12
        rows.push(Row { author: author })
        let _ = db.exec("INSERT INTO card VALUES (${author})")
    }
    mut cases = 0
    mut disagree = 0
    for a in [Allow.Yes, Allow.No, Allow.Own] {
        for who in 0..12 {
            cases = cases + 1
            let avra = rows.filter((r) -> a.allows(r.author, who)).length
            if avra != count_sql(db, a, who) { disagree = disagree + 1 }
        }
    }
    "${cases} cases over ${rows.length} rows, ${disagree} disagree"
}

match Db.memory() {
    .Ok(db) -> println(run(db)),
    .Err(_) -> println("no db"),
}
```

### `fuzz_hole4.av`

```avra
use @std.sqlite.open.{Db}

enum Allow { Yes, No, Own }

impl Allow {
    fn allows(owner: int, who: int) -> bool {
        match self {
            .Yes -> true
            .No -> false
            .Own -> who != 0 && owner == who
        }
    }
    /// The same cell as a SQL condition: the fold under test.
    fn clause() -> string {
        match self {
            .Yes -> "1"
            .No -> "0"
            .Own -> "author = ? AND ? = ?2"
        }
    }
}

type Row = { author: int }

fn lcg(s: int) -> int { (s * 1103515245 + 12345) % 2147483648 }

fn count_sql(db: Db, a: Allow, who: int) -> int {
    let s? = match db.prepare("SELECT count(*) FROM card WHERE ${a.clause()}") { .Ok(s) -> s, .Err(_) -> null } else { return -1 }
    if a is .Own {
        let _ = s.bind_int(1, who)
        let _ = s.bind_int(2, who)
    }
    let _ = s.step()
    let n = s.int_at(0) catch -1
    let _ = s.finalize()
    n
}

fn run(db: Db) -> string {
    let _ = db.exec("CREATE TABLE card (author INTEGER)")
    mut seed = 42
    mut rows: List<Row> = []
    for i in 0..2000 {
        seed = lcg(seed)
        let author = seed % 12
        rows.push(Row { author: author })
        let _ = db.exec("INSERT INTO card VALUES (${author})")
    }
    mut cases = 0
    mut disagree = 0
    for a in [Allow.Yes, Allow.No, Allow.Own] {
        for who in 0..12 {
            cases = cases + 1
            let avra = rows.filter((r) -> a.allows(r.author, who)).length
            if avra != count_sql(db, a, who) { disagree = disagree + 1 }
        }
    }
    "${cases} cases over ${rows.length} rows, ${disagree} disagree"
}

match Db.memory() {
    .Ok(db) -> println(run(db)),
    .Err(_) -> println("no db"),
}
```

### `libcheck.av`

```avra
enum Kind { User, Service, Agent, Anonymous }
type Actor = { id: int, kind: Kind }
type Presented = { header: string? }
export enum Allow { Yes, No, Own }
export const yes: Allow = Allow.Yes
export const no: Allow = Allow.No
export const own: Allow = Allow.Own

impl Allow {
    /// `own` never matches actor 0.
    fn allows(owner: int, who: int) -> bool {
        match self { .Yes -> true, .No -> false, .Own -> who != 0 && owner == who }
    }
}

export type Permit<R> = { role: R, read: Allow, create: Allow, update: Allow, delete: Allow }
export type Assign<R> = { by: R, may_assign: List<R> }
export type Membership<R> = { who: int, role: R, share: int, version: int, permit: Permit<R> }
export enum Verb { Read, Create, Update, Delete, AssignRole }
export enum AuthError { Unauthenticated, SessionExpired, NotFound, Forbidden(v: Verb), Gone, Conflict(v: Verb) }

export trait Policy<R> {
    fn owner() -> int
    fn read(m: Membership<R>) -> bool { m.permit.read.allows(self.owner(), m.who) }
    fn create(m: Membership<R>) -> bool { m.permit.create.allows(self.owner(), m.who) }
    fn update(m: Membership<R>, next: Self) -> bool { m.permit.update.allows(self.owner(), m.who) }
    fn delete(m: Membership<R>) -> bool { m.permit.delete.allows(self.owner(), m.who) }
}

export trait IdentityProvider { fn proven(p: Presented) -> Result<Actor, AuthError> }
export trait SessionStore {
    fn opened(id: string, now: int) -> Actor?
    fn ended(id: string) -> bool
}
export trait MembershipSource { fn role_of(share: int, who: int) -> int? }
println("${Allow.Own.allows(0, 0)} ${Allow.Own.allows(7, 7)}")
```

## v2 (Actor; the policy spelling pending): the commit kernel

### `kernel.av`

```avra
enum Verb { Read, Create, Update, Delete }
enum Kind { User, Service, Agent, Anonymous }
enum AuthError { Unauthenticated, SessionExpired, NotFound, Forbidden(v: Verb), Gone, Conflict(v: Verb) }

/// Who acts. Id 0 is reserved: no actor row ever holds it.
type Actor = { id: int, kind: Kind }

/// `Author` is DERIVED from `@owner`, never assigned.
enum BoardRole { Owner, Editor, Viewer, Author }
type Member = { actor: int, share: int, role: BoardRole }

/// `@in board`, `@owner author`, `@server import_key`.
type Card = { id: int = 0, board: int, author: int, title: string, import_key: string = "" }

// PLACEHOLDER policy: verb -> allowed roles, whatever the ruled spelling.
fn allowed(v: Verb) -> List<BoardRole> {
    match v {
        .Read -> [.Owner, .Editor, .Viewer]
        .Create -> [.Owner, .Editor]
        .Update -> [.Owner, .Editor, .Author]
        .Delete -> [.Owner, .Author]
    }
}

/// An actor's roles on one row: its member role in the row's share, plus `Author` when it owns the row.
fn roles_on(a: Actor, ms: List<Member>, row: Card) -> List<BoardRole> {
    let held = [m.role for m in ms if m.actor == a.id && m.share == row.board]
    if a.id != 0 && row.author == a.id { held.concat([BoardRole.Author]) } else { held }
}

fn permits(v: Verb, roles: List<BoardRole>) -> bool { allowed(v).any((r) -> roles.contains(r)) }

fn readable(a: Actor, ms: List<Member>, row: Card) -> bool { permits(.Read, roles_on(a, ms, row)) }

/// Create: the server stamps `@owner`, whatever the client sent.
fn commit_create(a: Actor, ms: List<Member>, sent: Card) -> Result<Card, AuthError> {
    let row = sent with { author: a.id }
    if !readable(a, ms, row) { return .Err(.NotFound) }
    if !permits(.Create, roles_on(a, ms, row)) { return .Err(.Forbidden(.Create)) }
    .Ok(row)
}

/// Update: `@owner` and `@in` never change here; a move is its own action.
fn commit_update(a: Actor, ms: List<Member>, now: Card, next: Card) -> Result<Card, AuthError> {
    if !readable(a, ms, now) { return .Err(.NotFound) }
    if next.author != now.author || next.board != now.board { return .Err(.Forbidden(.Update)) }
    if !permits(.Update, roles_on(a, ms, now)) { return .Err(.Forbidden(.Update)) }
    .Ok(next)
}

/// On-behalf-of: the service AND the user must each pass, for the same row.
fn commit_update_for(service: Actor, user: Actor, ms: List<Member>, now: Card, next: Card) -> Result<Card, AuthError> {
    let _ = commit_update(service, ms, now, next)?
    commit_update(user, ms, now, next)
}

/// A sync frame: rows the recipient reads, `@server` fields stripped, then re-checked.
fn frame(a: Actor, ms: List<Member>, rows: List<Card>) -> List<Card> {
    [r with { import_key: "" } for r in rows if readable(a, ms, r)]
}

fn frame_rechecked(a: Actor, ms: List<Member>, out: List<Card>) -> bool {
    out.all((r) -> readable(a, ms, r) && r.import_key == "")
}

fn said(r: Result<Card, AuthError>) -> string {
    match r {
        .Ok(c) -> "ok(author ${c.author})"
        .Err(e) -> match e {
            .NotFound -> "NotFound"
            .Forbidden(_) -> "Forbidden"
            .Unauthenticated or .SessionExpired or .Gone or .Conflict(_) -> "other"
        }
    }
}

let ada = Actor { id: 7, kind: .User }
let bob = Actor { id: 8, kind: .User }
let importer = Actor { id: 9, kind: .Service }
let visitor = Actor { id: 0, kind: .Anonymous }
let ms = [
    Member { actor: 7, share: 1, role: .Editor },
    Member { actor: 8, share: 1, role: .Viewer },
    Member { actor: 9, share: 1, role: .Editor },
]
let forged = Card { board: 1, author: 8, title: "x", import_key: "sk_live" }
let made = commit_create(ada, ms, forged)
println("1 forged author: ${said(made)}")
let card = made catch forged
println("2 move by update: ${said(commit_update(ada, ms, card, card with { board: 2 }))}, steal authorship: ${said(commit_update(ada, ms, card, card with { author: 7 + 1 }))}")
println("4 visitor (id 0) on an author-0 row: ${readable(visitor, ms, card with { author: 0 })}, updates it: ${said(commit_update(visitor, ms, card with { author: 0 }, card with { author: 0, title: "y" }))}")
println("5 secret in frame: ${frame(bob, ms, [card])[0].import_key == ""}, frame re-check: ${frame_rechecked(bob, ms, frame(bob, ms, [card]))}, unstripped re-check: ${frame_rechecked(bob, ms, [card])}")
println("deputy: importer for ada: ${said(commit_update_for(importer, ada, ms, card, card with { title: "z" }))}, importer for bob: ${said(commit_update_for(importer, bob, ms, card, card with { title: "z" }))}")
println("outsider reads share 1: ${readable(Actor { id: 42, kind: .User }, ms, card)}, updates: ${said(commit_update(Actor { id: 42, kind: .User }, ms, card, card))}")
```

### `members.av`

```avra
enum Verb { Read, Create, Update, Delete }
enum Kind { User, Service, Agent, Anonymous }
enum AuthError { Unauthenticated, SessionExpired, NotFound, Forbidden(v: Verb), Gone, Conflict(v: Verb) }

/// Who acts. Id 0 is reserved: no actor row ever holds it.
type Actor = { id: int, kind: Kind }

/// `Author` is DERIVED from `@owner`, never assigned.
enum BoardRole { Owner, Editor, Viewer, Author }
type Member = { actor: int, share: int, role: BoardRole }

/// `@in board`, `@owner author`, `@server import_key`.
type Card = { id: int = 0, board: int, author: int, title: string, import_key: string = "" }

// PLACEHOLDER policy: verb -> allowed roles, whatever the ruled spelling.
fn allowed(v: Verb) -> List<BoardRole> {
    match v {
        .Read -> [.Owner, .Editor, .Viewer]
        .Create -> [.Owner, .Editor]
        .Update -> [.Owner, .Editor, .Author]
        .Delete -> [.Owner, .Author]
    }
}

/// An actor's roles on one row: its member role in the row's share, plus `Author` when it owns the row.
fn roles_on(a: Actor, ms: List<Member>, row: Card) -> List<BoardRole> {
    let held = [m.role for m in ms if m.actor == a.id && m.share == row.board]
    if a.id != 0 && row.author == a.id { held.concat([BoardRole.Author]) } else { held }
}

fn permits(v: Verb, roles: List<BoardRole>) -> bool { allowed(v).any((r) -> roles.contains(r)) }

fn readable(a: Actor, ms: List<Member>, row: Card) -> bool { permits(.Read, roles_on(a, ms, row)) }

/// Create: the server stamps `@owner`, whatever the client sent.
fn commit_create(a: Actor, ms: List<Member>, sent: Card) -> Result<Card, AuthError> {
    let row = sent with { author: a.id }
    if !readable(a, ms, row) { return .Err(.NotFound) }
    if !permits(.Create, roles_on(a, ms, row)) { return .Err(.Forbidden(.Create)) }
    .Ok(row)
}

/// Update: `@owner` and `@in` never change here; a move is its own action.
fn commit_update(a: Actor, ms: List<Member>, now: Card, next: Card) -> Result<Card, AuthError> {
    if !readable(a, ms, now) { return .Err(.NotFound) }
    if next.author != now.author || next.board != now.board { return .Err(.Forbidden(.Update)) }
    if !permits(.Update, roles_on(a, ms, now)) { return .Err(.Forbidden(.Update)) }
    .Ok(next)
}

/// On-behalf-of: the service AND the user must each pass, for the same row.
fn commit_update_for(service: Actor, user: Actor, ms: List<Member>, now: Card, next: Card) -> Result<Card, AuthError> {
    let _ = commit_update(service, ms, now, next)?
    commit_update(user, ms, now, next)
}

/// A sync frame: rows the recipient reads, `@server` fields stripped, then re-checked.
fn frame(a: Actor, ms: List<Member>, rows: List<Card>) -> List<Card> {
    [r with { import_key: "" } for r in rows if readable(a, ms, r)]
}

fn frame_rechecked(a: Actor, ms: List<Member>, out: List<Card>) -> bool {
    out.all((r) -> readable(a, ms, r) && r.import_key == "")
}

fn said(r: Result<Card, AuthError>) -> string {
    match r {
        .Ok(c) -> "ok(author ${c.author})"
        .Err(e) -> match e {
            .NotFound -> "NotFound"
            .Forbidden(_) -> "Forbidden"
            .Unauthenticated or .SessionExpired or .Gone or .Conflict(_) -> "other"
        }
    }
}

/// Roles each role may assign. PLACEHOLDER spelling, as the policy's.
fn assignable(by: BoardRole) -> List<BoardRole> {
    match by {
        .Owner -> [.Owner, .Editor, .Viewer]
        .Editor -> [.Editor, .Viewer]
        .Viewer or .Author -> []
    }
}

/// A membership row is updated only by an actor who may assign BOTH its current role and the new one,
/// and never so that the share loses its last owner.
fn commit_set_role(by: Actor, ms: List<Member>, target: Member, next: BoardRole) -> Result<Member, AuthError> {
    let mine? = ms.find(it.actor == by.id && it.share == target.share) else { return .Err(.NotFound) }
    let may = assignable(mine.role)
    if !may.contains(target.role) || !may.contains(next) { return .Err(.Forbidden(.Update)) }
    let owners = ms.filter((m) -> m.share == target.share && m.role == BoardRole.Owner).length
    if target.role == BoardRole.Owner && next != BoardRole.Owner && owners == 1 { return .Err(.Conflict(.Update)) }
    .Ok(target with { role: next })
}

fn told(r: Result<Member, AuthError>) -> string {
    match r {
        .Ok(m) -> "ok(${if m.role == BoardRole.Viewer { "viewer" } else { "changed" }})"
        .Err(e) -> match e {
            .Forbidden(_) -> "Forbidden"
            .Conflict(_) -> "Conflict"
            .NotFound -> "NotFound"
            .Unauthenticated or .SessionExpired or .Gone -> "other"
        }
    }
}

let ms = [
    Member { actor: 1, share: 1, role: .Owner },
    Member { actor: 7, share: 1, role: .Editor },
    Member { actor: 8, share: 1, role: .Editor },
]
let ed = Actor { id: 7, kind: .User }
let owner = Actor { id: 1, kind: .User }
println("3 editor demotes the owner: ${told(commit_set_role(ed, ms, ms[0], .Viewer))}, editor demotes an editor: ${told(commit_set_role(ed, ms, ms[2], .Viewer))}, editor makes an owner: ${told(commit_set_role(ed, ms, ms[2], .Owner))}")
println("last owner demotes self: ${told(commit_set_role(owner, ms, ms[0], .Editor))}")
```

### `rand.av`

```avra
use @std.text.{base64url}
use @std.hash.{blake3_hex}

extern fn avra_random_bytes(n: int) -> Bytes?

let raw = avra_random_bytes(32)!
let token = "avt_${base64url(raw)}"
println("${token.length} ${blake3_hex(token.bytes()).length}")
```

## v2 (the owner's ruled policy shape): what parses today

### `p1_owner.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer }
type Card = { id: int = 0, board: int, author: int, locked: bool = false }

policy Card { read: member, create: [.Owner, .Editor], update: [.Owner, .Editor, .Author].when { c -> !c.locked }, delete: [.Owner, .Author], archive: [.Owner] }
println("x")
```

### `p2_typed.av`

```avra
use @std.meta.{Code}
enum BoardRole { Owner, Editor, Commenter, Viewer, Author }
type Card = { id: int = 0, board: int, author: int, locked: bool = false }

component policy(over: Code) {
    read: List<BoardRole> = []
    create: List<BoardRole> = []
    update: List<BoardRole> = []
    delete: List<BoardRole> = []
    body: Code
    fn expand() -> Code { quote { 1 } }
}

policy Card { read: [.Owner], create: [.Owner, .Editor] }
println("x")
```

### `p3a.av`

```avra
enum BoardRole { Owner, Editor, Commenter, Viewer, Author }

component policy {
    read: List<BoardRole> = []
    create: List<BoardRole> = []
    update: List<BoardRole> = []
    delete: List<BoardRole> = []
}

policy card_policy { read: [.Owner, .Editor, .Viewer], create: [.Owner, .Editor], delete: [.Owner, .Author] }
println("${card_policy.create.length} ${card_policy.delete.contains(.Author)}")
```

### `p3_unknown.av`

```avra
enum BoardRole { Owner, Editor }
component policy {
    read: List<BoardRole> = []
}
policy card_policy {
    read: [.Owner]
    archive: [.Owner]
}
println("${card_policy.read.length}")
```

### `a_code_setting.av`

```avra
use @std.meta.{Code}
component policy {
    read: Code
}
policy card_policy { read: [.Owner, .Editor] }
println("x")
```

### `b_when.av`

```avra
enum BoardRole { Owner, Editor }
type Card = { locked: bool = false }
type Roles = { roles: List<BoardRole>, guard: fn(Card) -> bool }
fn roles(rs: List<BoardRole>) -> Roles { Roles { roles: rs, guard: (c: Card) -> true } }
impl Roles {
    fn when(f: fn(Card) -> bool) -> Roles { self with { guard: f } }
}
let r = roles([.Owner, .Editor]).when { c -> !c.locked }
println("${r.roles.length} ${(r.guard)(Card { locked: true })}")
```

### `b_when_list.av`

```avra
enum BoardRole { Owner, Editor }
type Card = { locked: bool = false }
let r = [BoardRole.Owner].when { c -> !c.locked }
println("x")
```

### `b_impl_list.av`

```avra
enum BoardRole { Owner, Editor }
type Card = { locked: bool = false }
type Rule = { roles: List<BoardRole>, guard: fn(Card) -> bool }
impl List<BoardRole> {
    fn when(f: fn(Card) -> bool) -> Rule { Rule { roles: self, guard: f } }
}
let r: Rule = [BoardRole.Owner, BoardRole.Editor].when { c -> !c.locked }
println("${r.roles.length} ${(r.guard)(Card { locked: false })}")
```

### `b_trait_list2.av`

```avra
enum BoardRole { Owner, Editor }
type Card = { locked: bool = false }
type Rule = { roles: List<BoardRole>, guard: fn(Card) -> bool }
trait Guards {
    fn when(f: fn(Card) -> bool) -> Rule
}
impl Guards for List<BoardRole> {
    fn when(f: fn(Card) -> bool) -> Rule { Rule { roles: self, guard: f } }
}
let r: Rule = [BoardRole.Owner, BoardRole.Editor].when { c -> !c.locked }
let s: Rule = [.Owner].when { c -> c.locked }
println("${r.roles.length} ${(r.guard)(Card { locked: false })} ${s.roles.length}")
```

### `b_trait_list3.av`

```avra
enum BoardRole { Owner, Editor }
type Card = { locked: bool = false }
type Rule<R> = { roles: List<R>, guard: fn(Card) -> bool }
trait Guards<R> {
    fn when(f: fn(Card) -> bool) -> Rule<R>
}
impl Guards<T1> for List<T1> {
    fn when(f: fn(Card) -> bool) -> Rule<T1> { Rule { roles: self, guard: f } }
}
let r: Rule<BoardRole> = [BoardRole.Owner, BoardRole.Editor].when { c -> !c.locked }
println("${r.roles.length} ${(r.guard)(Card { locked: false })}")
```

### `b_trait_list4.av`

```avra
enum BoardRole { Owner, Editor }
type Card = { locked: bool = false }
type Rule<R, T> = { roles: List<R>, guard: fn(T) -> bool }
trait Guards<R, T> {
    fn when(f: fn(T) -> bool) -> Rule<R, T>
}
impl Guards<T1, T2> for List<T1> {
    fn when(f: fn(T2) -> bool) -> Rule<T1, T2> { Rule { roles: self, guard: f } }
}
let r: Rule<BoardRole, Card> = [BoardRole.Owner].when { c -> !c.locked }
println("${r.roles.length} ${(r.guard)(Card { locked: false })}")
```

### `c_typeargs.av`

```avra
enum BoardRole { Owner, Editor }
component policy<R> {
    read: List<R> = []
}
policy<BoardRole> card_policy { read: [.Owner] }
println("x")
```

### `d_enum_map.av`

```avra
enum BoardRole { Owner, Editor, Viewer }
let assigns = { .Owner: [BoardRole.Owner, BoardRole.Editor], .Editor: [BoardRole.Editor] }
println("x")
```

### `e_role_mark.av`

```avra
type id<T> = int
type Actor = { id: int }
type Card = { @role(Author) author: id<Actor>, @role(Assignee) assignees: List<id<Actor>> = [] }
println("x")
```

### `f_infer.av`

```avra
enum BoardRole { Owner, Editor, Author }
type Card = { locked: bool = false }
type Rule<R> = { roles: List<R>, guard: fn(Card) -> bool }
trait Guards<R> {
    fn when(f: fn(Card) -> bool) -> Rule<R>
}
impl Guards<T1> for List<T1> {
    fn when(f: fn(Card) -> bool) -> Rule<T1> { Rule { roles: self, guard: f } }
}
component policy<R> {
    read: List<R> = []
    update: Rule<R>
}
policy<BoardRole> card_policy {
    read: [.Owner, .Editor]
    update: [.Owner, .Author].when { c -> !c.locked }
}
println("${card_policy.read.length} ${card_policy.update.roles.length} ${(card_policy.update.guard)(Card { locked: true })}")
```

### `i_named_head.av`

```avra
use @std.meta.{Named}
enum BoardRole { Owner, Editor }
type Card = { id: int = 0 }
component policy(over: Named) {
    read: List<BoardRole> = []
}
policy Card { read: [.Owner] }
println("x")
```

### `ii_when_fn.av`

```avra
enum BoardRole { Owner, Editor, Author }
type Card = { locked: bool = false }
type Rule<R> = { roles: List<R>, guard: fn(Card) -> bool }
fn when<R>(roles: List<R>, f: fn(Card) -> bool) -> Rule<R> { Rule { roles: roles, guard: f } }
component policy<R> {
    update: Rule<R>
}
policy<BoardRole> card_policy {
    update: when([.Owner, .Author]) { c -> !c.locked }
}
println("${card_policy.update.roles.length} ${(card_policy.update.guard)(Card { locked: true })}")
```

### `iii_enum_setting.av`

```avra
enum BoardRole { Owner, Editor }
type Card = { locked: bool = false }
enum Allow<R> { Members, Roles(rs: List<R>), By(f: fn(Card, Card) -> bool) }
component policy<R> {
    create: Allow<R>
    update: Allow<R>
}
policy<BoardRole> card_policy {
    create: [.Owner, .Editor]
    update: (c: Card, next: Card) -> !c.locked
}
println("x")
```

### `iv_ref.av`

```avra
type Ref<T> = { id: int }
type Actor = { id: int, name: string }
type Card = { author: Ref<Actor>, assignees: List<Ref<Actor>> = [] }
let c = Card { author: Ref { id: 7 }, assignees: [Ref { id: 8 }] }
let a: Ref<Actor> = c.author
println("${a.id} ${c.assignees.length}")
```

### `v_id.av`

```avra
type id<T> = { raw: int }
type Actor = { id: int }
type Card = { author: id<Actor>, assignees: List<id<Actor>> = [] }
let c = Card { author: id { raw: 7 } }
println("${c.author.raw} ${c.assignees.length}")
```

### `v5_chain` (a two-module package: `src/gen/gen.av`, then `src/main.av`)

```avra
use @std.meta.{Type, Directive, Annotation, Named, beside, literal, type_named}

/// `@share(R)` on a model: its role enum is R.
export trait Shared {
    static fn derive(t: Type) -> List<Directive> { [] }
    static fn marks(t: Type) -> List<string> { ["share"] }
}

/// The role type a model's policy is over, found through its `@in` chain, and its derived roles.
export trait Policed {
    static fn derive(t: Type) -> List<Directive> {
        let roles = role_type(t) ?? "none"
        let derived = [m.args.first() ?? "?" for f in t.fields for m in f.marks if m.name == "role"]
        [beside(t, quote { fn policy_roles() -> string { ${literal("${roles} + ${derived.length} derived")} } })]
    }
    static fn marks(t: Type) -> List<string> { ["in", "role"] }
}

fn role_type(t: Type) -> string? {
    let target? = [m.args.first() ?? "" for f in t.fields for m in f.marks if m.name == "in"].first() else { return null }
    let share? = type_named(target) else { return null }
    let mark? = share_mark(share) else { return null }
    mark.args.first()
}

fn share_mark(t: Type) -> Annotation? {
    t.annotations.find(it.name == "share")
}

/// `@share(R)`: read by `Policed` through `Type.annotations`.
export fn share(_t: Type, _roles: Named) {}
```

```avra
use @std.meta.{derive}
use gen.{Shared, Policed, share}

enum BoardRole { Owner, Editor, Commenter, Viewer }

@derive(Shared)
@share(BoardRole)
type Board = { id: int = 0, name: string }

@derive(Policed)
type Card = { id: int = 0, @in(Board) board: int, @role(Author) author: int, @role(Assignee) assignees: List<int> = [], locked: bool = false }

println(policy_roles())
```
