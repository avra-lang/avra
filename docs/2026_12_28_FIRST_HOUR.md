# The first hour: 123 common mistakes, and what Avra answers

The spec `packages/std-avra/src/tests/first_hour_spec.av` now holds these programs and what each is told; this page is written from its `first_hour/programs.txt`.

Small wrong programs, written as somebody coming from Python, JavaScript, Go or Rust would write them. Each answer is where it stands
(line and column), its kind and its words. Tasks: avra-35ol.222.11.26, avra-35ol.222.11.45.

When first measured, on 2026-12-28 (trunk `65c329634c`), one reader judged of each whether this person would know what to type next:
nobody was told in 2, would not know in 66, nearly in 23, would know in 32. Those grades have not been judged again.

| What stands now | Programs |
|---|---|
| `check` says nothing | 3 |
| Told, and it stays so for the reason beside it | 35 |
| Told once, with what to do | 85 |

## `check` says nothing

### leading and

```text
let a = 1
let b = 2
if a == 1
    && b == 2 {
    println("both")
}
```

Avra says:

```text
(nothing)
```

Why it stays so: nothing is told: a line that begins in `&&` goes on from the one before it

### out of bounds

```text
let names = ["a"]
println(names[3])
```

Avra says:

```text
(nothing)
```

Why it stays so: nothing is told before it runs, and then the place, the index and the length are

### manifest none

```text
println("hi")
```

Its `avra.toml`:

```text

```

Avra says:

```text
(nothing)
```

Why it stays so: nothing is told of the package: the command says that no package stands there

## Told, and it stays so for the reason beside it

### use no braces

```text
use @std.io

println(io.read_text("a.txt") ?? "none")
```

Avra says:

```text
3:11 [member.absent] `io` has no member `read_text`
  help: `io` has no member
```

Why it stays so: it does not say to name what is wanted: `use @std.io.{read_text}`

### use wrong module

```text
use @std.fs.{read_text}

println("hi")
```

Avra says:

```text
1:1 no package `@std.fs` stands here
  help: a `use` names a package by the name its manifest gives it
```

Why it stays so: it does not say which packages there are

### use wrong name

```text
use @std.io.{read_file}

println("hi")
```

Avra says:

```text
1:1 [imports.no_name] `@std.io` declares no `read_file`
  help: a `use` takes a name its module declares
```

Why it stays so: it does not say which names the module declares

### not imported

```text
let text = read_text("a.txt")
println("hi")
```

Avra says:

```text
1:12 `read_text` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `read_text`, or `use` the module that exports it
```

Why it stays so: a toolchain on disk is where the `use` that brings it is found, and there it is told: bringing_spec holds that

### py no let

```text
total = 0
println("${total}")
```

Avra says:

```text
1:1 `total` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `total`, or `use` the module that exports it
```

Why it stays so: it does not write the declaration: `let total = 0`

### map bare keys

```text
let person = { name: "Ann", city: "Rome" }
println(person.name)
```

Avra says:

```text
1:16 `name` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `name`, or `use` the module that exports it
1:29 `city` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `city`, or `use` the module that exports it
2:15 [member.absent] `Map<…, string>` has no member `name`
  help: `Map<…, string>` has `take`, `length`, `get`, `set`, `has`, `keys` and 22 more
```

Why it stays so: three words of one mistake, and none says that a map's keys are texts, `{"name": "Ann"}`, or that a record is built by its type's name

### print int

```text
println(42)
```

Avra says:

```text
1:9 [closures.unfit_argument] `println` takes `string` for `line`, and this is `int`
  help: hand `println` a value of `string`, or convert this one
```

Why it stays so: it does not write the text: `"${4}"`

### print list

```text
let names = ["a", "b"]
println("${names}")
```

Avra says:

```text
2:12 [str_lit.unshown_shape] `List<…>` cannot stand in a string's hole — a hole shows text, a number, a truth or a value whose type has `Show`
  help: show what it holds: one that may be absent by `x ?? …`, a list by its parts' texts, joined
```

Why it stays so: it does not write the text: `names.join(", ")`

### py fstring

```text
let name = "Ann"
println(f"hi {name}")
```

Avra says:

```text
2:9 `f` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `f`, or `use` the module that exports it
```

Why it stays so: it does not say that a text's hole is `${name}`, with no `f` before it

### brace hole

```text
let name = "Ann"
println("hi {name}")
```

Avra says:

```text
1:5 [bindings.unread] nothing reads `name`
  help: take the line out; where only the work of what cannot fail is wanted, write `let _ = …`, or name it `_name`, which says that nothing reads it
```

Why it stays so: it does not say that a text's hole is `${name}`

### result as value

```text
fn save(n: int) -> Result<int, string> {
    if n < 0 { fail "no" }
    n
}

let kept = save(2) + 1
println("${kept}")
```

Avra says:

```text
6:12 [operators.operand] `+` takes `int`, `float` or `string`, and this is `Result<int, string>`
  help: work on a number the value holds, or give the type a method that says what this means
7:12 [str_lit.unshown_shape] `Result<int, string>` cannot stand in a string's hole — a hole shows text, a number, a truth or a value whose type has `Show`
  help: show what it holds: one that may be absent by `x ?? …`, a list by its parts' texts, joined
```

Why it stays so: two words of one mistake, and none says to take the failure first: `(save(2) catch 0) + 1`

### try catch

```text
fn load() -> Result<string, string> { "x" }

try {
    println(load()?)
} catch (e) {
    println("bad")
}
```

Avra says:

```text
3:1 `try` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `try`, or `use` the module that exports it
5:10 `e` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `e`, or `use` the module that exports it
3:1 `?` hands a failure or an absence on, so it stands in a fn that answers a `Result` or a nullable, and this one answers `void`
  help: answer a `Result` or a nullable, or take the failure here with `catch` or `??`
```

Why it stays so: three words of one mistake, and none says to write `load() catch e -> …`

### js await

```text
fn load() -> string { "x" }

let text = await load()
println(text)
```

Avra says:

```text
3:12 `await` is one of the language's own words, and cannot stand as a name
  help: none
```

Why it stays so: it does not say that a call is awaited by nobody, and a task by `t.await`

### spawn text

```text
fn load() -> string { "x" }

let t = spawn load()
println(t)
```

Avra says:

```text
4:9 [closures.unfit_argument] `println` takes `string` for `line`, and this is a `Task` whose parts are not known yet
  help: hand `println` a value of `string`, or convert this one
```

Why it stays so: it does not say that a task's answer is `t.await`

### field equals

```text
type User = { name: string, age: int }

let user = User { name = "Ann", age = 31 }
println(user.name)
```

Avra says:

```text
3:19 `name` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `name`, or `use` the module that exports it
3:33 `age` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `age`, or `use` the module that exports it
3:12 the field `name` is given no value, and it has no default
  help: give `name` a value here, or a default where its type declares it
3:12 the field `age` is given no value, and it has no default
  help: give `age` a value here, or a default where its type declares it
```

Why it stays so: four words of one mistake, and none says that a field is written `name: "Ann"`

### method in type

```text
type User = {
    name: string

    fn shout() -> string { self.name }
}

println("hi")
```

Avra says:

```text
4:5 expected ":"
  help: none
```

Why it stays so: it does not say that a method stands in an `impl User { … }`

### self param

```text
type User = { name: string }

impl User {
    fn shout(self) -> string { self.name.upper() }
}

println(User { name: "Ann" }.shout())
```

Avra says:

```text
4:14 `self` is one of the language's own words, and cannot stand as a name
  help: none
```

Why it stays so: it does not say that a method takes `self` without naming it

### forgot answer

```text
fn twice(n: int) -> int {
    let out = n * 2
}

println("${twice(2)}")
```

Avra says:

```text
1:25 this is `void`, and `int` is wanted here — the two cannot be one
  help: convert the value to `int`, or want `void` here
```

Why it stays so: it does not say that the last statement is the answer, and that a `let` is none

### no answer type

```text
fn twice(n: int) {
    return n * 2
}

println("${twice(2)}")
```

Avra says:

```text
2:12 [block.value_unanswered] a fn that declares no answer answers nothing, and this `int` would be dropped: `twice` declares none
  help: declare it — `-> int` — or drop it where it is read: `let _ = …`
5:12 [str_lit.unshown_nothing] `void` cannot stand in a string's hole — it is no value, and a hole shows one
  help: call it on a line of its own, or let it answer what the text is to say
```

Why it stays so: a second word where the fn is read, of what its missing answer makes there

### no answer type tail

```text
fn twice(n: int) {
    n * 2
}

println("${twice(2)}")
```

Avra says:

```text
2:5 [block.value_unanswered] a fn that declares no answer answers nothing, and this `int` would be dropped: `twice` declares none
  help: declare it — `-> int` — or drop it where it is read: `let _ = …`
5:12 [str_lit.unshown_nothing] `void` cannot stand in a string's hole — it is no value, and a hole shows one
  help: call it on a line of its own, or let it answer what the text is to say
```

Why it stays so: a second word where the fn is read, of what its missing answer makes there

### if no else

```text
fn sign(n: int) -> string {
    if n < 0 { "minus" }
}

println(sign(2))
```

Avra says:

```text
1:27 this is `void`, and `string` is wanted here — the two cannot be one
  help: convert the value to `string`, or want `void` here
```

Why it stays so: it does not say to write the `else`

### ts type names

```text
fn twice(n: number) -> number { n * 2 }

println("${twice(2)}")
```

Avra says:

```text
1:13 [declarations.foreign_word] `number` is no word of Avra, and nothing in scope declares it
  help: write `int`
1:33 [operators.operand] `*` takes `int` or `float`, and this is `number`
  help: work on a number the value holds, or give the type a method that says what this means
```

Why it stays so: a second word where the parameter is read, of the type that is none

### rust type names

```text
fn twice(n: i32) -> i32 { n * 2 }

println("${twice(2)}")
```

Avra says:

```text
1:13 [externs.width] `i32` is a width of C's, and stands only as an `extern fn`'s seat or its answer
  help: write `int`
1:21 [externs.width] `i32` is a width of C's, and stands only as an `extern fn`'s seat or its answer
  help: write `int`
```

Why it stays so: each `i32` is told where it stands

### semicolons

```text
let a = 1;
let b = 2;
println("${a + b}");
```

Avra says:

```text
1:10 [block.semicolon] a statement ends where its line does, with no `;`
  help: take the `;` out, and begin what follows it on a line of its own
2:10 [block.semicolon] a statement ends where its line does, with no `;`
  help: take the `;` out, and begin what follows it on a line of its own
3:20 [block.semicolon] a statement ends where its line does, with no `;`
  help: take the `;` out, and begin what follows it on a line of its own
```

Why it stays so: each `;` is a mistake of its own, told where it stands

### leading dot

```text
let names = ["b", "a"]
let shown = names
    .map(it.upper())
    .join(",")
println(shown)
```

Avra says:

```text
3:12 [member.absent] `string` has no member `upper`
  help: `string` has `contains`, `starts_with`, `ends_with`, `strip_suffix`, `strip_prefix`, `index_of` and 9 more
```

Why it stays so: it does not say that a text has no method that changes the case of its letters

### int and float

```text
let price = 2.5
let count = 3
println("${price * count}")
```

Avra says:

```text
3:20 this is `int`, and `float` is wanted here — the two cannot be one
  help: convert the value to `float`, or want `int` here
```

Why it stays so: it does not say how an `int` becomes a `float`

### int division

```text
let average = 7 / 2
let ratio: float = average
println("${ratio}")
```

Avra says:

```text
2:12 this is `int`, and `float` is wanted here — the two cannot be one
  help: convert the value to `float`, or want `int` here
```

Why it stays so: it does not say how an `int` becomes a `float`

### parse number

```text
let n = int("42")
println("${n + 1}")
```

Avra says:

```text
1:12 [type_expr.called] `int` is a type, and only a type that stands over another is called
  help: write a value of `int` as its own literal, or take what a fn answers
```

Why it stays so: it does not say that `parse_int` reads a number of a text

### named arg equals

```text
fn greet(name: string, word: string = "hi") { println("${word} ${name}") }

greet("Ann", word="yo")
```

Avra says:

```text
3:14 expected ":"
  help: none
```

Why it stays so: it does not say that an argument is named `name: "Ann"`

### append method

```text
mut names = ["a"]
names.append("b")
println(names.join(","))
```

Avra says:

```text
2:6 [member.absent] `List<string>` has no member `append`
  help: `List<string>` has `map`, `filter`, `filter_map`, `flat_map`, `take`, `drop` and 36 more
```

Why it stays so: it does not say that `push` is the method: six names are listed, and that is none of them

### to string

```text
let n = 2
println(n.toString())
```

Avra says:

```text
2:10 [member.absent] `int` has no member `toString`
  help: `int` has `wrapping_add`, `wrapping_sub`, `wrapping_mul`, `wrapping_shl`, `checked_add`, `checked_sub` and 3 more
```

Why it stays so: it does not say that a number is shown in a text's hole: `"${n}"`

### rust macro

```text
println!("hi")
```

Avra says:

```text
1:8 this is `fn(string)`, and a nullable value is wanted here — the two cannot be one
  help: convert the value to a nullable value, or want `fn(string)` here
```

Why it stays so: it does not say that `println("hi")` is written with no `!`

### test js

```text
test "adds" {
    1 + 1 == 2
}
```

Avra says:

```text
1:1 `test` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `test`, or `use` the module that exports it
```

Why it stays so: it does not say to write a `spec`

### test assert

```text
fn add(a: int, b: int) -> int { a + b }

spec "add" {
    given "two numbers" {
        then "it adds" { assert add(1, 2) == 3 }
    }
}
```

Avra says:

```text
5:26 `assert` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `assert`, or `use` the module that exports it
3:1 [specs.unrun] nothing runs this `spec` — a `spec` runs at the top level of a `*_spec.av` file of `tests/`, and nowhere else
  help: write it at the top level of a `*_spec.av` file of `tests/`
```

Why it stays so: two words, and neither says that a `then` ends in the truth it holds, with no `assert`

### manifest path

```text
println("hi")
```

Its `avra.toml`:

```text
[package]
name = "manifest_path"
version = "0.1.0"

[bin]
name = "manifest_path"
path = "src/app.av"
```

Avra says:

```text
1:1 [declarations.statement_apart] a module file holds declarations, and only the entry `src/app.av` runs statements
  help: move it into a `fn`, or into the entry
```

Why it stays so: it does not say that the manifest's `path` names no file

## Told once, with what to do

### py import

```text
import json

println("hi")
```

Avra says:

```text
1:1 [declarations.foreign_word] `import` is no word of Avra, and nothing in scope declares it
  help: write `use @std.io.{read_text}`
```

### py from import

```text
from std.io import read_text

println("hi")
```

Avra says:

```text
1:1 [declarations.foreign_mark] `from` is another language's, and Avra reads none here
  help: write `use @std.io.{read_text}`
```

### js import

```text
import { read_text } from "std/io"

println("hi")
```

Avra says:

```text
1:1 [declarations.foreign_mark] `import` is another language's, and Avra reads none here
  help: write `use @std.io.{read_text}`
```

### slash use

```text
use @std/io.{read_text}

println("hi")
```

Avra says:

```text
1:9 [declarations.foreign_mark] `/` is another language's, and Avra reads none here
  help: write `use @std.io.{read_text}`
```

### rust use

```text
use std::io::{read_text}

println("hi")
```

Avra says:

```text
1:8 [declarations.foreign_mark] `::` is another language's, and Avra reads none here
  help: write `use @std.io.{read_text}`
```

What the help leads to:

```text
use @std.io.{read_text}

println(read_text("a.txt") ?? "none")
```

### js let reassign

```text
let total = 0
for n in [1, 2, 3] {
    total = total + n
}
println("${total}")
```

Avra says:

```text
3:5 a write lands in a `mut` binding's cell, and this target names none
  help: declare the binding `mut`, or write through a path that names one
```

### js const var

```text
var count = 1
println("${count}")
```

Avra says:

```text
1:1 [declarations.foreign_word] `var` is no word of Avra, and nothing in scope declares it
  help: write `mut count = 1`
```

### rust let mut

```text
let mut count = 1
count = count + 1
println("${count}")
```

Avra says:

```text
1:1 [declarations.foreign_mark] `let mut` is another language's, and Avra reads none here
  help: write `mut count = 1`
```

What the help leads to:

```text
mut count = 1
count = count + 1
println("${count}")
```

### go short decl

```text
count := 1
println("${count}")
```

Avra says:

```text
1:7 [declarations.foreign_mark] `:=` is another language's, and Avra reads none here
  help: write `let total = 1`
```

### plus equals

```text
mut count = 1
count += 1
println("${count}")
```

Avra says:

```text
2:7 [declarations.foreign_mark] `+=` is another language's, and Avra reads none here
  help: write `count = count + 1`
```

### increment

```text
mut count = 1
count++
println("${count}")
```

Avra says:

```text
2:6 [declarations.foreign_mark] `++` is another language's, and Avra reads none here
  help: write `count = count + 1`
```

### push on let

```text
let names = ["a"]
names.push("b")
println(names.join(","))
```

Avra says:

```text
2:6 `names` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may
  help: declare the binding `mut`, or write a new value of your own
```

### mutate param

```text
fn add(names: List<string>, name: string) {
    names.push(name)
}

mut all = ["a"]
add(all, "b")
println(all.join(","))
```

Avra says:

```text
2:10 `names` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may
  help: declare the binding `mut`, or write a new value of your own
```

### null not handled

```text
fn first_word(line: string) -> string? {
    if line == "" { return null }
    line
}

let word = first_word("hello")
println("length ${word.length}")
```

Avra says:

```text
7:23 [nullable.member] `string?` may be absent, and a value that may be absent has no member `length`
  help: reach through the absence with `?.length`, answer it first with `??`, or name what is there: `let v? = … else { … }`
```

### null passed

```text
fn greet(name: string) { println("hi ${name}") }

let names: Map<string, string> = {"a": "Ann"}
greet(names.get("a"))
```

Avra says:

```text
4:7 [closures.unfit_argument] `greet` takes `string` for `name`, and this is `string?`
  help: answer its absence first — `x ?? …`, `x!`, or read it where `if x != null { … }` found it
```

### undefined nil

```text
fn find(id: int) -> string? {
    if id == 1 { return "Ann" }
    return None
}

println(find(1) ?? "nobody")
```

Avra says:

```text
3:12 [declarations.foreign_word] `None` is no word of Avra, and nothing in scope declares it
  help: write `null`
```

### truthy

```text
let names = ["a"]
if names.length {
    println("some")
}
```

Avra says:

```text
2:4 [branches.test_untrue] a test is a `bool`, and `names.length` is `int`: no other value is read as true or false
  help: write `names.length != 0`
```

What the help leads to:

```text
let names = ["a"]
if names.length != 0 {
    println("some")
}
```

### truthy null

```text
let name: string? = "Ann"
if name {
    println(name)
}
```

Avra says:

```text
2:4 [branches.test_untrue] a test is a `bool`, and `name` is `string?`: no other value is read as true or false
  help: write `name != null`
```

What the help leads to:

```text
let name: string? = "Ann"
if name != null {
    println(name)
}
```

### map one name

```text
let ages = {"Ann": 31, "Bob": 25}
for name in ages {
    println(name)
}
```

Avra says:

```text
2:13 a map walks as key and value — `for k, v in m` binds both
  help: name the key and the value: `for k, v in m { … }`
```

### map tuple

```text
let ages = {"Ann": 31, "Bob": 25}
for (name, age) in ages {
    println("${name} ${age}")
}
```

Avra says:

```text
2:1 [declarations.foreign_mark] `for (` is another language's, and Avra reads none here
  help: write `for i in 0..3 { println("${i}") }`
```

### map index

```text
let ages = {"Ann": 31}
println("${ages["Ann"]}")
```

Avra says:

```text
2:16 [maps.indexed] `[…]` reads a list by a place in it, and `ages` is `Map<string, int>`
  help: write `ages.get("Ann") ?? …`, past the `??` what it is where the map holds no such key
```

What the help leads to:

```text
let ages = {"Ann": 31}
println("${ages.get("Ann") ?? 0}")
```

### map index write

```text
mut ages = {"Ann": 31}
ages["Bob"] = 25
println("${ages.length}")
```

Avra says:

```text
2:5 [maps.indexed] `[…]` reads a list by a place in it, and `ages` is `Map<string, int>`
  help: write `ages.set("Bob", 25)`
```

What the help leads to:

```text
mut ages = {"Ann": 31}
ages.set("Bob", 25)
println("${ages.length}")
```

### text plus int

```text
let age = 31
println("age: " + age)
```

Avra says:

```text
2:19 [operators.text_unjoined] `+` joins a text to a text, and `age` is `int`
  help: write `"age: ${age}"`
```

What the help leads to:

```text
let age = 31
println("age: ${age}")
```

### print word

```text
print("hello")
```

Avra says:

```text
1:1 [declarations.foreign_word] `print` is no word of Avra, and nothing in scope declares it
  help: write `println("hello")`
```

### console log

```text
console.log("hello")
```

Avra says:

```text
1:1 [declarations.foreign_word] `console` is no word of Avra, and nothing in scope declares it
  help: write `println("hello")`
```

### js template

```text
let name = "Ann"
println(`hi ${name}`)
```

Avra says:

```text
2:9 [declarations.foreign_mark] ``` is another language's, and Avra reads none here
  help: write `"hi ${name}"`
```

### single quotes

```text
let name = 'Ann'
println(name)
```

Avra says:

```text
1:12 [declarations.foreign_mark] `'` is another language's, and Avra reads none here
  help: write `"Ann"`
```

### unused result

```text
fn save(n: int) -> Result<int, string> {
    if n < 0 { fail "no" }
    n
}

save(-1)
println("saved")
```

Avra says:

```text
6:1 [block.failure_dropped] a `Result<int, string>` is read, never dropped: where it failed, nobody is told
  help: hand the failure on with `?`, answer it with `catch`, or read both sides with `match`
```

### throw error

```text
fn half(n: int) -> int {
    if n < 0 { throw "negative" }
    n / 2
}

println("${half(4)}")
```

Avra says:

```text
2:16 [declarations.foreign_word] `throw` is no word of Avra, and nothing in scope declares it
  help: write `fail "why"`
```

### fail plain

```text
fn half(n: int) -> int {
    if n < 0 { fail "negative" }
    n / 2
}

println("${half(4)}")
```

Avra says:

```text
2:16 [failures.fail_unanswered] `fail` hands a failure to who called, so it stands in a fn that answers a `Result`, and this one answers `int`
  help: write the fn's answer as `-> Result<int, string>`
```

What the help leads to:

```text
fn half(n: int) -> Result<int, string> {
    if n < 0 { fail "negative" }
    n / 2
}

println("${half(4) catch 0}")
```

### question at plain

```text
fn load() -> Result<string, string> { "x" }

fn shown() -> string {
    let text = load()?
    text
}

println(shown())
```

Avra says:

```text
3:15 `?` hands a failure or an absence on, so it stands in a fn that answers a `Result` or a nullable, and this one answers `string`
  help: answer a `Result` or a nullable, or take the failure here with `catch` or `??`
```

### js async fn

```text
async fn load() -> string { "x" }

println("hi")
```

Avra says:

```text
1:1 [declarations.foreign_mark] `async` is another language's, and Avra reads none here
  help: write `fn twice(n: int) -> int { n * 2 }`
```

### py class

```text
class User {
    name: string
}

println("hi")
```

Avra says:

```text
1:1 [declarations.foreign_word] `class` is no word of Avra, and nothing in scope declares it
  help: write `type User = { name: string }`
```

### rust struct

```text
struct User {
    name: string
}

println("hi")
```

Avra says:

```text
1:1 [declarations.foreign_word] `struct` is no word of Avra, and nothing in scope declares it
  help: write `type User = { name: string }`
```

### ts interface

```text
interface User {
    name: string
}

println("hi")
```

Avra says:

```text
1:1 [declarations.foreign_word] `interface` is no word of Avra, and nothing in scope declares it
  help: write `type User = { name: string }`
```

### type no equals

```text
type User {
    name: string
}

println("hi")
```

Avra says:

```text
1:6 [records.no_equals] a type's name is followed by `=`, then its shape
  help: write the `=`: `type Name = { … }`
```

### new call

```text
type User = { name: string, age: int }

let user = new User("Ann", 31)
println(user.name)
```

Avra says:

```text
3:12 [declarations.foreign_word] `new` is no word of Avra, and nothing in scope declares it
  help: write `User { name: "Ann" }`
```

### constructor call

```text
type User = { name: string, age: int }

let user = User("Ann", 31)
println(user.name)
```

Avra says:

```text
3:16 [type_expr.called] `User` is a type, and only a type that stands over another is called
  help: make one: `User { … }`
```

### call named ctor

```text
type User = { name: string, age: int }

let user = User(name: "Ann", age: 31)
println(user.name)
```

Avra says:

```text
3:16 [type_expr.called] `User` is a type, and only a type that stands over another is called
  help: make one: `User { … }`
```

### missing field

```text
type User = { name: string, age: int }

let user = User { name: "Ann" }
println(user.name)
```

Avra says:

```text
3:12 the field `age` is given no value, and it has no default
  help: give `age` a value here, or a default where its type declares it
```

### field typo

```text
type User = { name: string, age: int }

let user = User { name: "Ann", age: 31 }
println(user.nmae)
```

Avra says:

```text
4:13 [member.absent] `User` has no member `nmae`
  help: `User` has `name`, `age`
```

### literal field typo

```text
type User = { name: string, age: int }

let user = User { nam: "Ann", age: 31 }
println(user.name)
```

Avra says:

```text
3:19 `User` declares no field `nam`
  help: write a field `User` declares: `name`, `age`
```

### this word

```text
type User = { name: string }

impl User {
    fn shown() -> string { this.name }
}

println(User { name: "Ann" }.shown())
```

Avra says:

```text
4:28 [declarations.foreign_word] `this` is no word of Avra, and nothing in scope declares it
  help: write `self`
```

### bare field in method

```text
type User = { name: string }

impl User {
    fn shown() -> string { name }
}

println(User { name: "Ann" }.shown())
```

Avra says:

```text
4:28 [declarations.member_bare] `name` is a field of `User`, and a method reads it through `self`
  help: write `self.name`
```

### write self unmarked

```text
type Counter = { n: int }

impl Counter {
    fn bump() { self.n = self.n + 1 }
}

mut c = Counter { n: 0 }
c.bump()
println("${c.n}")
```

Avra says:

```text
4:17 `bump` writes `self`, and only a `mut fn` writes its receiver
  help: declare it `mut fn bump`
```

### colon answer

```text
fn twice(n: int): int {
    n * 2
}

println("${twice(2)}")
```

Avra says:

```text
1:17 [declarations.foreign_mark] `:` is another language's, and Avra reads none here
  help: write `-> int`
```

### function word

```text
function twice(n: int) -> int {
    n * 2
}

println("${twice(2)}")
```

Avra says:

```text
1:1 [declarations.foreign_mark] `function` is another language's, and Avra reads none here
  help: write `fn twice(n: int) -> int { n * 2 }`
```

What the help leads to:

```text
fn twice(n: int) -> int { n * 2 }

println("${twice(2)}")
```

### def word

```text
def twice(n):
    return n * 2

println("${twice(2)}")
```

Avra says:

```text
1:1 [declarations.foreign_mark] `def` is another language's, and Avra reads none here
  help: write `fn twice(n: int) -> int { n * 2 }`
```

### go func

```text
func twice(n int) int {
    return n * 2
}

println("${twice(2)}")
```

Avra says:

```text
1:1 [declarations.foreign_mark] `func` is another language's, and Avra reads none here
  help: write `fn twice(n: int) -> int { n * 2 }`
```

### untyped param

```text
fn twice(n) -> int { n * 2 }

println("${twice(2)}")
```

Avra says:

```text
1:10 [declarations.seat_untyped] `n` of `twice` names no type, and a fn says what it takes
  help: write its type after it: `n: int`, or `fn twice<T>(n: T)` where any will do
```

### py type names

```text
fn shout(s: str) -> str { s }

println(shout("a"))
```

Avra says:

```text
1:13 [declarations.foreign_word] `str` is no word of Avra, and nothing in scope declares it
  help: write `string`
```

### array type

```text
fn total(ns: int[]) -> int { ns.length }

println("${total([1])}")
```

Avra says:

```text
1:17 [declarations.foreign_mark] `[]` is another language's, and Avra reads none here
  help: write `List<int>`
```

### elif word

```text
let n = 2
if n == 1 {
    println("one")
} elif n == 2 {
    println("two")
}
```

Avra says:

```text
4:3 [declarations.foreign_mark] `elif` is another language's, and Avra reads none here
  help: write `else if`
```

### else next line

```text
let n = 2
if n == 1 {
    println("one")
}
else {
    println("two")
}
```

Avra says:

```text
5:1 [branches.else_alone] an `else` follows the block of the `if` it answers, and none ends here
  help: begin it on the line that block closes on: `if test { … } else { … }`
```

What the help leads to:

```text
let n = 2
if n == 1 {
    println("one")
} else {
    println("two")
}
```

### and or words

```text
let n = 2
if n > 1 and n < 5 {
    println("in")
}
```

Avra says:

```text
2:10 [declarations.foreign_mark] `and` is another language's, and Avra reads none here
  help: write `&&`
```

What the help leads to:

```text
let n = 2
if n > 1 && n < 5 {
    println("in")
}
```

### not word

```text
let on = false
if not on { println("off") }
```

Avra says:

```text
2:4 [declarations.foreign_word] `not` is no word of Avra, and nothing in scope declares it
  help: write `!on`
```

What the help leads to:

```text
let on = false
if !on { println("off") }
```

### triple equals

```text
let n = 2
if n === 2 { println("two") }
```

Avra says:

```text
2:6 [operators.third_equals] `==` and `!=` compare by value, and neither takes another `=`
  help: take the third `=` out
```

### ternary

```text
let n = 2
let word = n > 1 ? "many" : "one"
println(word)
```

Avra says:

```text
2:18 [declarations.foreign_mark] `?` is another language's, and Avra reads none here
  help: write `if n > 1 { "many" } else { "one" }`
```

What the help leads to:

```text
let n = 2
let word = if n > 1 { "many" } else { "one" }
println(word)
```

### default args call

```text
fn greet(name: string, word: string = "hi") { println("${word} ${name}") }

greet()
```

Avra says:

```text
3:6 [closures.unfilled_seat] the seat `name: string` has no default, and the call fills it neither where an argument stands nor by name
  help: hand `name` a value where it stands among the arguments
```

### too many args

```text
fn greet(name: string) { println("hi ${name}") }

greet("Ann", "Bob")
```

Avra says:

```text
3:6 [closures.past_seats] this call hands over 2, and the fn takes 1: each argument fills a seat of its own
  help: leave off what no seat takes, or name a fn that takes as many
```

### wrong arg type

```text
fn twice(n: int) -> int { n * 2 }

println("${twice("2")}")
```

Avra says:

```text
3:18 [closures.unfit_argument] `twice` takes `int` for `n`, and this is `string`
  help: hand `twice` a value of `int`, or convert this one
```

### match misses

```text
enum Shape { Round, Square, Flat }

fn told(s: Shape) -> string {
    match s {
        .Round -> "round"
        .Square -> "square"
    }
}

println(told(Shape.Flat))
```

Avra says:

```text
4:5 [arms.missed] `match` misses `.Flat`
  help: add an arm for `.Flat`, or a `_ ->` arm if the rest is one answer
```

### match fat arrow

```text
enum Shape { Round, Square }

fn told(s: Shape) -> string {
    match s {
        Shape.Round => "round",
        Shape.Square => "square",
    }
}

println(told(Shape.Round))
```

Avra says:

```text
5:21 [declarations.foreign_mark] `=>` is another language's, and Avra reads none here
  help: write `1 -> "one"`
```

### switch case

```text
let n = 2
switch n {
    case 1: println("one")
    default: println("other")
}
```

Avra says:

```text
2:1 [declarations.foreign_mark] `switch` is another language's, and Avra reads none here
  help: write `match n { 1 -> println("one"), _ -> println("other") }`
```

What the help leads to:

```text
let n = 2
match n { 1 -> println("one"), _ -> println("other") }
```

### rust variant

```text
enum Shape { Round, Square }

let s = Shape::Round
println("ok")
```

Avra says:

```text
3:14 [declarations.foreign_mark] `::` is another language's, and Avra reads none here
  help: write `Shape.Round`
```

### match misspelt

```text
enum Shape { Round, Square }

fn told(s: Shape) -> string {
    match s {
        .Round -> "round"
        .Sqare -> "square"
    }
}

println(told(Shape.Round))
```

Avra says:

```text
6:9 [member.absent] `Shape` has no member `Sqare`
  help: `Shape` has `Square`, `Round`, `all`
```

### name typo

```text
let message = "hi"
println(mesage)
```

Avra says:

```text
2:9 `mesage` is not defined — nothing in scope declares it, and no `use` brings it
  help: did you mean `message`?
```

### method typo

```text
let names = ["a"]
println("${names.lenght}")
```

Avra says:

```text
2:17 [member.absent] `List<string>` has no member `lenght`
  help: `List<string>` has `length`, `map`, `filter`, `filter_map`, `flat_map`, `take` and 36 more
```

### len call

```text
let names = ["a"]
println("${len(names)}")
```

Avra says:

```text
2:12 [declarations.foreign_word] `len` is no word of Avra, and nothing in scope declares it
  help: write `names.length`
```

### length call

```text
let names = ["a"]
println("${names.length()}")
```

Avra says:

```text
2:17 this is called, and it is `int` — only a fn is called
  help: name a fn here, or read the value without `(…)`
```

### arrow lambda

```text
let twice = [1, 2].map(n => n * 2)
println("${twice.length}")
```

Avra says:

```text
1:26 [declarations.foreign_mark] `=>` is another language's, and Avra reads none here
  help: write `(n) -> n * 2`
```

### rust closure

```text
let twice = [1, 2].map(|n| n * 2)
println("${twice.length}")
```

Avra says:

```text
1:24 [declarations.foreign_mark] `|` is another language's, and Avra reads none here
  help: write `(n) -> n * 2`
```

What the help leads to:

```text
let twice = [1, 2].map((n) -> n * 2)
println("${twice.length}")
```

### c for

```text
for (let i = 0; i < 3; i++) {
    println("${i}")
}
```

Avra says:

```text
1:1 [declarations.foreign_mark] `for (` is another language's, and Avra reads none here
  help: write `for i in 0..3 { println("${i}") }`
```

### py range

```text
for i in range(3) {
    println("${i}")
}
```

Avra says:

```text
1:10 [declarations.foreign_word] `range` is no word of Avra, and nothing in scope declares it
  help: write `0..3`
```

### js for of

```text
for (n of [1, 2]) {
    println("${n}")
}
```

Avra says:

```text
1:1 [declarations.foreign_mark] `for (` is another language's, and Avra reads none here
  help: write `for i in 0..3 { println("${i}") }`
```

### while true

```text
mut n = 0
while true { n = n + 1; if n > 3 { break } }
println("${n}")
```

Avra says:

```text
2:23 [block.semicolon] a statement ends where its line does, with no `;`
  help: take the `;` out, and begin what follows it on a line of its own
```

### hash comment

```text
# says hi
println("hi")
```

Avra says:

```text
1:1 [declarations.foreign_mark] `#` is another language's, and Avra reads none here
  help: write `// why`
```

### block comment

```text
/* says hi */
println("hi")
```

Avra says:

```text
1:1 [declarations.foreign_mark] `/*` is another language's, and Avra reads none here
  help: write `// why`
```

### main fn

```text
fn main() {
    println("hi")
}
```

Avra says:

```text
1:1 [declarations.main_uncalled] nothing calls `main`: a program is the lines of its entry, run from the top
  help: take its lines out of `main` and let them stand in the file by themselves, or call it: `main()`
```

What the help leads to:

```text
println("hi")
```

### test then no given

```text
fn add(a: int, b: int) -> int { a + b }

spec "add" {
    then "it adds" { add(1, 2) == 3 }
}
```

Avra says:

```text
3:1 [specs.unrun] nothing runs this `spec` — a `spec` runs at the top level of a `*_spec.av` file of `tests/`, and nowhere else
  help: write it at the top level of a `*_spec.av` file of `tests/`
```

### test not bool

```text
fn add(a: int, b: int) -> int { a + b }

spec "add" {
    given "two numbers" {
        then "it adds" { add(1, 2) }
    }
}
```

Avra says:

```text
3:1 [specs.unrun] nothing runs this `spec` — a `spec` runs at the top level of a `*_spec.av` file of `tests/`, and nowhere else
  help: write it at the top level of a `*_spec.av` file of `tests/`
```

### manifest key

```text
println("hi")
```

Its `avra.toml`:

```text
[package]
name = "manifest_key"
verison = "0.1.0"

[bin]
name = "manifest_key"
path = "src/main.av"
```

Avra says:

```text
avra.toml 3:1 [manifest.unread] a manifest says only what is read of it, and nothing reads `verison` of `[package]`
  help: it may give `name`, `version`, `description`, `license`, `authors`, `repository`
```

### manifest section

```text
println("hi")
```

Its `avra.toml`:

```text
[package]
name = "manifest_section"
version = "0.1.0"

[binary]
name = "manifest_section"
path = "src/main.av"
```

Avra says:

```text
avra.toml 5:1 [manifest.unread] a manifest says only what is read of it, and nothing reads a section `[binary]`
  help: its sections are `[package]`, `[lib]`, `[bin]`, `[dependencies]`, `[link]`, `[build]`, `[lifted]`, `[process.tools]`, `[tool]`, `[test]`, `[gate]`, `[dev]`
```

### manifest dep

```text
println("hi")
```

Its `avra.toml`:

```text
[package]
name = "manifest_dep"
version = "0.1.0"

[bin]
name = "manifest_dep"
path = "src/main.av"

[dependencies]
left-pad = "1.0"
```

Avra says:

```text
avra.toml 10:1 [manifest.unfit] `left-pad` of `[dependencies]` is a row, `{ key = value }`, and `"1.0"` is not
  help: write `"left-pad" = { path = "…" }`
```

### manifest no version

```text
println("hi")
```

Its `avra.toml`:

```text
[package]
name = "manifest_no_version"

[bin]
name = "manifest_no_version"
path = "src/main.av"
```

Avra says:

```text
avra.toml 1:1 [manifest.owed] `[package]` owes `version`, which release of it this is, and does not give it
  help: write `version = "0.1.0"`
```
