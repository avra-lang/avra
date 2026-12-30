# The first hour: 123 common mistakes, and what Avra answers

Small wrong programs, written as somebody coming from Python, JavaScript, Go or Rust would write them, with the words of
`avra3 check` as measured on 2026-12-28 (trunk `65c329634c`). Each is graded by one question: *would this person know what to type next?*
The grades are one reader's judgement. Task: avra-35ol.222.11.26.

| Would they know? | Programs |
|---|---|
| Nobody is told | 2 |
| Would not know what to type next | 66 |
| Nearly | 23 |
| Would know what to type next | 32 |

## Nobody is told

`check` passes, then the program fails in the build or does nothing.

### untyped param

```text
fn twice(n) -> int { n * 2 }

println("${twice(2)}")
```

Avra says:

```text
line 1: the compiler failed here: `twice@untyped_param/<int>` is asked of a definition that declares no generic fn of its name
```

### main fn

```text
fn main() {
    println("hi")
}
```

Avra says:

```text
(nothing)
```

## Would not know what to type next

### py import

```text
import json

println("hi")
```

Avra says:

```text
line 1: `import` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `import`, or `use` the module that exports it
```

### py from import

```text
from std.io import read_text

println("hi")
```

Avra says:

```text
line 1: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
```

### js import

```text
import { read_text } from "std/io"

println("hi")
```

Avra says:

```text
line 1: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
```

### rust use

```text
use std::io::{read_text}

println("hi")
```

Avra says:

```text
line 1: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
line 1: no module `std` in this package
  help: a module is a file, or a directory below its sources' root
```

### use no braces

```text
use @std.io

println(io.read_text("a.txt") ?? "none")
```

Avra says:

```text
line 3: error[member.absent]: `io` has no member `read_text`
  help: `io` has no member
```

### js const var

```text
var count = 1
println("${count}")
```

Avra says:

```text
line 1: `var` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `var`, or `use` the module that exports it
line 2: `count` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `count`, or `use` the module that exports it
line 1: a write lands in a `mut` binding's cell, and this target names none
  help: declare the binding `mut`, or write through a path that names one
```

### rust let mut

```text
let mut count = 1
count = count + 1
println("${count}")
```

Avra says:

```text
line 1: `mut` is one of the language's own words, and cannot stand as a name
line 1: a path through this `else` goes on past it, and the `let` holds nothing there
  help: leave on every path: `return`, `fail`, `break` or `continue`
line 2: a write lands in a `mut` binding's cell, and this target names none
  help: declare the binding `mut`, or write through a path that names one
```

### go short decl

```text
count := 1
println("${count}")
```

Avra says:

```text
line 1: expected a name or "{"
```

### plus equals

```text
mut count = 1
count += 1
println("${count}")
```

Avra says:

```text
line 2: expected a value
```

### increment

```text
mut count = 1
count++
println("${count}")
```

Avra says:

```text
line 2: expected a value
line 3: error[operators.operand]: `+` takes `int`, `float` or `string`, and this is `void`
  help: work on a number the value holds, or give the type a method that says what this means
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
line 3: `None` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `None`, or `use` the module that exports it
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
line 2: this is `bool`, and `int` is wanted here — the two cannot be one
  help: convert the value to `int`, or want `bool` here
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
line 2: expected a name
line 3: error[str_lit.unshown_nothing]: `void` cannot stand in a string's hole — it is no value, and a hole shows one
  help: call it on a line of its own, or let it answer what the text is to say
```

### map index

```text
let ages = {"Ann": 31}
println("${ages["Ann"]}")
```

Avra says:

```text
line 2: this is a `Map` whose parts are not known yet, and a `List` whose parts are not known yet is wanted here — the two cannot be one
  help: convert the value to a `List` whose parts are not known yet, or want a `Map` whose parts are not known yet here
line 2: this is `string`, and `int` is wanted here — the two cannot be one
  help: convert the value to `int`, or want `string` here
```

### map index write

```text
mut ages = {"Ann": 31}
ages["Bob"] = 25
println("${ages.length}")
```

Avra says:

```text
line 2: this is a `Map` whose parts are not known yet, and a `List` whose parts are not known yet is wanted here — the two cannot be one
  help: convert the value to a `List` whose parts are not known yet, or want a `Map` whose parts are not known yet here
line 2: this is `string`, and `int` is wanted here — the two cannot be one
  help: convert the value to `int`, or want `string` here
```

### map bare keys

```text
let person = { name: "Ann", city: "Rome" }
println(person.name)
```

Avra says:

```text
line 1: `name` is not defined — nothing in scope declares it, and no `use` brings it
  help: bring it: `use @std.meta.{name}`
line 1: `city` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `city`, or `use` the module that exports it
line 2: error[member.absent]: `Map<…, string>` has no member `name`
  help: `Map<…, string>` has `take`, `length`, `get`, `set`, `has`, `keys` and 22 more
```

### text plus int

```text
let age = 31
println("age: " + age)
```

Avra says:

```text
line 2: error[closures.unfit_argument]: `println` takes `string` for `line`, and this is `int`
  help: hand `println` a value of `string`, or convert this one
line 2: this is `string`, and `int` is wanted here — the two cannot be one
  help: convert the value to `int`, or want `string` here
```

### print word

```text
print("hello")
```

Avra says:

```text
line 1: `print` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `print`, or `use` the module that exports it
```

### console log

```text
console.log("hello")
```

Avra says:

```text
line 1: `console` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `console`, or `use` the module that exports it
```

### js template

```text
let name = "Ann"
println(`hi ${name}`)
```

Avra says:

```text
line 2: expected ")"
```

### py fstring

```text
let name = "Ann"
println(f"hi {name}")
```

Avra says:

```text
line 2: `f` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `f`, or `use` the module that exports it
line 1: error[bindings.unread]: nothing reads `name`
  help: take the line out; where only the work of what cannot fail is wanted, write `let _ = …`, or name it `_name`, which says that nothing reads it
```

### brace hole

```text
let name = "Ann"
println("hi {name}")
```

Avra says:

```text
line 1: error[bindings.unread]: nothing reads `name`
  help: take the line out; where only the work of what cannot fail is wanted, write `let _ = …`, or name it `_name`, which says that nothing reads it
```

### single quotes

```text
let name = 'Ann'
println(name)
```

Avra says:

```text
line 1: expected a value
```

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
line 6: error[operators.operand]: `+` takes `int`, `float` or `string`, and this is `Result<int, string>`
  help: work on a number the value holds, or give the type a method that says what this means
line 7: error[str_lit.unshown_shape]: `Result<int, string>` cannot stand in a string's hole — a hole shows text, a number, a truth or a value whose type has `Show`
  help: show what it holds: one that may be absent by `x ?? …`, a list by its parts' texts, joined
```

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
line 3: `try` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `try`, or `use` the module that exports it
line 5: `e` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `e`, or `use` the module that exports it
line 3: `?` hands a failure or an absence on, so it stands in a fn that answers a `Result` or a nullable, and this one answers `void`
  help: answer a `Result` or a nullable, or take the failure here with `catch` or `??`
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
line 2: `throw` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `throw`, or `use` the module that exports it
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
line 2: error[member.absent]: `int` has no member `Err`
  help: `int` has no member
```

### js async fn

```text
async fn load() -> string { "x" }

println("hi")
```

Avra says:

```text
line 1: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
```

### js await

```text
fn load() -> string { "x" }

let text = await load()
println(text)
```

Avra says:

```text
line 3: `await` is one of the language's own words, and cannot stand as a name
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
line 1: `class` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `class`, or `use` the module that exports it
line 2: error[type_expr.no_value]: `string` is a type, and a value is wanted here
  help: write a value of `string` as its own literal, or take what a fn answers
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
line 1: `struct` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `struct`, or `use` the module that exports it
line 2: error[type_expr.no_value]: `string` is a type, and a value is wanted here
  help: write a value of `string` as its own literal, or take what a fn answers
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
line 1: `interface` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `interface`, or `use` the module that exports it
line 2: error[type_expr.no_value]: `string` is a type, and a value is wanted here
  help: write a value of `string` as its own literal, or take what a fn answers
```

### new call

```text
type User = { name: string, age: int }

let user = new User("Ann", 31)
println(user.name)
```

Avra says:

```text
line 3: `new` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `new`, or `use` the module that exports it
```

### field equals

```text
type User = { name: string, age: int }

let user = User { name = "Ann", age = 31 }
println(user.name)
```

Avra says:

```text
line 3: `name` is not defined — nothing in scope declares it, and no `use` brings it
  help: bring it: `use @std.meta.{name}`
line 3: `age` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `age`, or `use` the module that exports it
line 3: the field `name` is given no value, and it has no default
  help: give `name` a value here, or a default where its type declares it
line 3: the field `age` is given no value, and it has no default
  help: give `age` a value here, or a default where its type declares it
```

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
line 4: expected ":"
line 5: error[block.unbegun]: no statement begins with this, and the line before does not go on here
  help: take it out, open what it closes, or end the line before in its operator: which is meant, nothing here says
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
line 4: `this` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `this`, or `use` the module that exports it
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
line 4: `name` is not defined — nothing in scope declares it, and no `use` brings it
  help: bring it: `use @std.meta.{name}`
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
line 1: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
line 5: error[str_lit.unshown_nothing]: `void` cannot stand in a string's hole — it is no value, and a hole shows one
  help: call it on a line of its own, or let it answer what the text is to say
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
line 3: expected "by"
```

### def word

```text
def twice(n):
    return n * 2

println("${twice(2)}")
```

Avra says:

```text
line 1: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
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
line 1: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
```

### ts type names

```text
fn twice(n: number) -> number { n * 2 }

println("${twice(2)}")
```

Avra says:

```text
line 1: `number` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `number`, or `use` the module that exports it
line 1: error[operators.operand]: `*` takes `int` or `float`, and this is `number`
  help: work on a number the value holds, or give the type a method that says what this means
```

### py type names

```text
fn shout(s: str) -> str { s }

println(shout("a"))
```

Avra says:

```text
line 1: `str` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `str`, or `use` the module that exports it
```

### array type

```text
fn total(ns: int[]) -> int { ns.length }

println("${total([1])}")
```

Avra says:

```text
line 1: expected ")"
line 1: error[member.absent]: `int` has no member `length`
  help: `int` has `wrapping_add`, `wrapping_sub`, `wrapping_mul`, `wrapping_shl`, `checked_add`, `checked_sub` and 3 more
line 3: this is a `List` whose parts are not known yet, and `int` is wanted here — the two cannot be one
  help: convert the value to `int`, or want a `List` whose parts are not known yet here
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
line 4: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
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
line 5: error[branches.else_alone]: an `else` follows the block of the `if` it answers, and none ends here
  help: write its `if` before it, `if test { … } else { … }`: what it tests, nothing here says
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
line 2: expected "{"
line 4: expected "}"
line 2: this is called, and it is `int` — only a fn is called
  help: name a fn here, or read the value without `(…)`
```

### not word

```text
let on = false
if not on { println("off") }
```

Avra says:

```text
line 2: `not` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `not`, or `use` the module that exports it
line 1: error[bindings.unread]: nothing reads `on`
  help: take the line out; where only the work of what cannot fail is wanted, write `let _ = …`, or name it `_on`, which says that nothing reads it
```

### ternary

```text
let n = 2
let word = n > 1 ? "many" : "one"
println(word)
```

Avra says:

```text
line 2: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
line 2: `?` carries on what a nullable or a `Result` holds, and this is `int`
  help: drop the `?` — only a nullable or a `Result` carries on
line 2: error[failures.handed_nowhere]: `?` leaves the body it stands in, and this one stands in none
  help: take the failure here with `catch`, or the absence with `??`; or write this in a fn that answers it
line 3: error[closures.unfit_argument]: `println` takes `string` for `line`, and this is `bool`
  help: hand `println` a value of `string`, or convert this one
```

### parse number

```text
let n = int("42")
println("${n + 1}")
```

Avra says:

```text
line 1: error[type_expr.called]: `int` is a type, and only a type that stands over another is called
  help: write a value of `int` as its own literal, or take what a fn answers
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
line 5: expected ":"
line 8: error[block.unbegun]: no statement begins with this, and the line before does not go on here
  help: take it out, open what it closes, or end the line before in its operator: which is meant, nothing here says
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
line 5: expected "by"
```

### name typo

```text
let message = "hi"
println(mesage)
```

Avra says:

```text
line 2: `mesage` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `mesage`, or `use` the module that exports it
line 1: error[bindings.unread]: nothing reads `message`
  help: take the line out; where only the work of what cannot fail is wanted, write `let _ = …`, or name it `_message`, which says that nothing reads it
```

### len call

```text
let names = ["a"]
println("${len(names)}")
```

Avra says:

```text
line 2: `len` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `len`, or `use` the module that exports it
```

### append method

```text
mut names = ["a"]
names.append("b")
println(names.join(","))
```

Avra says:

```text
line 2: error[member.absent]: `List<string>` has no member `append`
  help: `List<string>` has `map`, `filter`, `filter_map`, `flat_map`, `take`, `drop` and 36 more
```

### to string

```text
let n = 2
println(n.toString())
```

Avra says:

```text
line 2: error[member.absent]: `int` has no member `toString`
  help: `int` has `wrapping_add`, `wrapping_sub`, `wrapping_mul`, `wrapping_shl`, `checked_add`, `checked_sub` and 3 more
```

### arrow lambda

```text
let twice = [1, 2].map(n => n * 2)
println("${twice.length}")
```

Avra says:

```text
line 1: expected ":"
line 2: error[member.absent]: `bool` has no member `length`
  help: `bool` has no member
```

### rust closure

```text
let twice = [1, 2].map(|n| n * 2)
println("${twice.length}")
```

Avra says:

```text
line 1: expected ")"
line 2: error[member.absent]: `int` has no member `length`
  help: `int` has `wrapping_add`, `wrapping_sub`, `wrapping_mul`, `wrapping_shl`, `checked_add`, `checked_sub` and 3 more
```

### c for

```text
for (let i = 0; i < 3; i++) {
    println("${i}")
}
```

Avra says:

```text
line 1: expected a name
```

### py range

```text
for i in range(3) {
    println("${i}")
}
```

Avra says:

```text
line 1: `range` is not defined — nothing in scope declares it, and no `use` brings it
  help: bring it: `use @std.validate.{range}`
```

### js for of

```text
for (n of [1, 2]) {
    println("${n}")
}
```

Avra says:

```text
line 1: expected a name
```

### hash comment

```text
# says hi
println("hi")
```

Avra says:

```text
line 1: error[block.unbegun]: no statement begins with this, and the line before does not go on here
  help: take it out, open what it closes, or end the line before in its operator: which is meant, nothing here says
```

### block comment

```text
/* says hi */
println("hi")
```

Avra says:

```text
line 1: error[block.unbegun]: no statement begins with this, and the line before does not go on here
  help: take it out, open what it closes, or end the line before in its operator: which is meant, nothing here says
```

### rust macro

```text
println!("hi")
```

Avra says:

```text
line 1: this is `fn(string)`, and a nullable value is wanted here — the two cannot be one
  help: convert the value to a nullable value, or want `fn(string)` here
```

### test js

```text
test "adds" {
    1 + 1 == 2
}
```

Avra says:

```text
line 1: `test` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `test`, or `use` the module that exports it
```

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
line 5: `assert` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `assert`, or `use` the module that exports it
line 3: error[specs.unrun]: nothing runs this `spec` — a `spec` runs at the top level of a `*_spec.av` file of `tests/`, and nowhere else
  help: write it at the top level of a `*_spec.av` file of `tests/`
```

## Nearly

### slash use

```text
use @std/io.{read_text}

println("hi")
```

Avra says:

```text
line 1: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
line 1: `@std` is one word, and a package is named by its scope and its name: `@scope.name`
  help: name the package as its manifest does, its scope first — `use @std.text.{from_codepoint}`
```

### use wrong module

```text
use @std.fs.{read_text}

println("hi")
```

Avra says:

```text
line 1: no package `@std.fs` stands here
  help: a `use` names a package by the name its manifest gives it
```

### use wrong name

```text
use @std.io.{read_file}

println("hi")
```

Avra says:

```text
line 1: error[imports.no_name]: `@std.io` declares no `read_file`
  help: a `use` takes a name its module declares
```

### not imported

```text
let text = read_text("a.txt")
println("hi")
```

Avra says:

```text
line 1: `read_text` is not defined — nothing in scope declares it, and no `use` brings it
  help: bring it: `use @std.io.{read_text}` or `use @std.validate.{read_text}`
line 1: error[bindings.unread]: nothing reads `text`
  help: take the line out; where only the work of what cannot fail is wanted, write `let _ = …`, or name it `_text`, which says that nothing reads it
```

### py no let

```text
total = 0
println("${total}")
```

Avra says:

```text
line 1: `total` is not defined — nothing in scope declares it, and no `use` brings it
  help: declare `total`, or `use` the module that exports it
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
line 3: error[closures.unfit_argument]: `println` takes `string` for `line`, and this is `string?`
  help: answer its absence first — `x ?? …`, `x!`, or read it where `if x != null { … }` found it
line 2: this is `string?`, and `bool` is wanted here — the two cannot be one
  help: answer its absence first — `x ?? …`, `x!`, or read it where `if x != null { … }` found it
```

### print int

```text
println(42)
```

Avra says:

```text
line 1: error[closures.unfit_argument]: `println` takes `string` for `line`, and this is `int`
  help: hand `println` a value of `string`, or convert this one
```

### print list

```text
let names = ["a", "b"]
println("${names}")
```

Avra says:

```text
line 2: error[str_lit.unshown_shape]: `List<…>` cannot stand in a string's hole — a hole shows text, a number, a truth or a value whose type has `Show`
  help: show what it holds: one that may be absent by `x ?? …`, a list by its parts' texts, joined
```

### spawn text

```text
fn load() -> string { "x" }

let t = spawn load()
println(t)
```

Avra says:

```text
line 4: error[closures.unfit_argument]: `println` takes `string` for `line`, and this is a `Task` whose parts are not known yet
  help: hand `println` a value of `string`, or convert this one
```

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
line 4: `self` is one of the language's own words, and cannot stand as a name
line 4: error[member.absent]: `string` has no member `upper`
  help: `string` has `contains`, `starts_with`, `ends_with`, `strip_suffix`, `strip_prefix`, `index_of` and 9 more
```

### forgot answer

```text
fn twice(n: int) -> int {
    let out = n * 2
}

println("${twice(2)}")
```

Avra says:

```text
line 1: this is `void`, and `int` is wanted here — the two cannot be one
  help: convert the value to `int`, or want `void` here
```

### no answer type

```text
fn twice(n: int) {
    return n * 2
}

println("${twice(2)}")
```

Avra says:

```text
line 2: error[block.value_unanswered]: a fn that declares no answer answers nothing, and this `int` would be dropped: `twice` declares none
  help: declare it — `-> int` — or drop it where it is read: `let _ = …`
line 5: error[str_lit.unshown_nothing]: `void` cannot stand in a string's hole — it is no value, and a hole shows one
  help: call it on a line of its own, or let it answer what the text is to say
```

### no answer type tail

```text
fn twice(n: int) {
    n * 2
}

println("${twice(2)}")
```

Avra says:

```text
line 2: error[block.value_unanswered]: a fn that declares no answer answers nothing, and this `int` would be dropped: `twice` declares none
  help: declare it — `-> int` — or drop it where it is read: `let _ = …`
line 5: error[str_lit.unshown_nothing]: `void` cannot stand in a string's hole — it is no value, and a hole shows one
  help: call it on a line of its own, or let it answer what the text is to say
```

### if no else

```text
fn sign(n: int) -> string {
    if n < 0 { "minus" }
}

println(sign(2))
```

Avra says:

```text
line 1: this is `void`, and `string` is wanted here — the two cannot be one
  help: convert the value to `string`, or want `void` here
```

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
line 3: error[member.absent]: `string` has no member `upper`
  help: `string` has `contains`, `starts_with`, `ends_with`, `strip_suffix`, `strip_prefix`, `index_of` and 9 more
```

### triple equals

```text
let n = 2
if n === 2 { println("two") }
```

Avra says:

```text
line 2: error[operators.third_equals]: `==` and `!=` compare by value, and neither takes another `=`
  help: take the third `=` out
line 2: this is called, and it is `int` — only a fn is called
  help: name a fn here, or read the value without `(…)`
```

### int and float

```text
let price = 2.5
let count = 3
println("${price * count}")
```

Avra says:

```text
line 3: this is `int`, and `float` is wanted here — the two cannot be one
  help: convert the value to `float`, or want `int` here
```

### int division

```text
let average = 7 / 2
let ratio: float = average
println("${ratio}")
```

Avra says:

```text
line 2: this is `int`, and `float` is wanted here — the two cannot be one
  help: convert the value to `float`, or want `int` here
```

### named arg equals

```text
fn greet(name: string, word: string = "hi") { println("${word} ${name}") }

greet("Ann", word="yo")
```

Avra says:

```text
line 3: expected ":"
```

### wrong arg type

```text
fn twice(n: int) -> int { n * 2 }

println("${twice("2")}")
```

Avra says:

```text
line 3: error[closures.unfit_argument]: `twice` takes `int` for `n`, and this is `string`
  help: hand `twice` a value of `int`, or convert this one
```

### rust variant

```text
enum Shape { Round, Square }

let s = Shape::Round
println("ok")
```

Avra says:

```text
line 3: error[block.same_line]: this stands past where its statement ended
  help: begin it on a line of its own, or take it out: which is meant, nothing here says
line 3: error[type_expr.no_value]: `Shape` is a type, and a value is wanted here
  help: name a variant of it: `Shape.Round`
```

### manifest path

```text
--- toml
[package]
name = "manifest_path"
version = "0.1.0"

[bin]
name = "manifest_path"
path = "src/app.av"
---
println("hi")
```

Avra says:

```text
line 1: error[declarations.statement_apart]: a module file holds declarations, and only the entry `src/app.av` runs statements
  help: move it into a `fn`, or into the entry
```

### manifest dep

```text
--- toml
[package]
name = "manifest_dep"
version = "0.1.0"

[bin]
name = "manifest_dep"
path = "src/main.av"

[dependencies]
left-pad = "1.0"
---
println("hi")
```

Avra says:

```text
  help: write `"left-pad" = { path = "…" }`
```

## Would know what to type next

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
line 3: a write lands in a `mut` binding's cell, and this target names none
  help: declare the binding `mut`, or write through a path that names one
```

### push on let

```text
let names = ["a"]
names.push("b")
println(names.join(","))
```

Avra says:

```text
line 2: `names` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may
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
line 2: `names` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may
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
line 7: error[nullable.member]: `string?` may be absent, and a value that may be absent has no member `length`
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
line 4: error[closures.unfit_argument]: `greet` takes `string` for `name`, and this is `string?`
  help: answer its absence first — `x ?? …`, `x!`, or read it where `if x != null { … }` found it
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
line 2: a map walks as key and value — `for k, v in m` binds both
  help: name the key and the value: `for k, v in m { … }`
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
line 6: error[block.failure_dropped]: a `Result<int, string>` is read, never dropped: where it failed, nobody is told
  help: hand the failure on with `?`, answer it with `catch`, or read both sides with `match`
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
line 3: `?` hands a failure or an absence on, so it stands in a fn that answers a `Result` or a nullable, and this one answers `string`
  help: answer a `Result` or a nullable, or take the failure here with `catch` or `??`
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
line 1: error[records.no_equals]: a type's name is followed by `=`, then its shape
  help: write the `=`: `type Name = { … }`
```

### constructor call

```text
type User = { name: string, age: int }

let user = User("Ann", 31)
println(user.name)
```

Avra says:

```text
line 3: error[type_expr.called]: `User` is a type, and only a type that stands over another is called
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
line 3: error[type_expr.called]: `User` is a type, and only a type that stands over another is called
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
line 3: the field `age` is given no value, and it has no default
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
line 4: error[member.absent]: `User` has no member `nmae`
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
line 3: `User` declares no field `nam`
  help: write a field `User` declares: `name`, `age`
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
line 4: `bump` writes `self`, and only a `mut fn` writes its receiver
  help: declare it `mut fn bump`
```

### rust type names

```text
fn twice(n: i32) -> i32 { n * 2 }

println("${twice(2)}")
```

Avra says:

```text
line 1: error[externs.width]: `i32` is a width of C's, and stands only as an `extern fn`'s seat or its answer
  help: write `int`
line 1: error[externs.width]: `i32` is a width of C's, and stands only as an `extern fn`'s seat or its answer
  help: write `int`
```

### semicolons

```text
let a = 1;
let b = 2;
println("${a + b}");
```

Avra says:

```text
line 1: error[block.semicolon]: a statement ends where its line does, with no `;`
  help: take the `;` out, and begin what follows it on a line of its own
line 2: error[block.semicolon]: a statement ends where its line does, with no `;`
  help: take the `;` out, and begin what follows it on a line of its own
line 3: error[block.semicolon]: a statement ends where its line does, with no `;`
  help: take the `;` out, and begin what follows it on a line of its own
```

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
both
```

### default args call

```text
fn greet(name: string, word: string = "hi") { println("${word} ${name}") }

greet()
```

Avra says:

```text
line 3: error[closures.unfilled_seat]: the seat `name: string` has no default, and the call fills it neither where an argument stands nor by name
  help: hand `name` a value where it stands among the arguments
```

### too many args

```text
fn greet(name: string) { println("hi ${name}") }

greet("Ann", "Bob")
```

Avra says:

```text
line 3: error[closures.past_seats]: this call hands over 2, and the fn takes 1: each argument fills a seat of its own
  help: leave off what no seat takes, or name a fn that takes as many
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
line 4: error[arms.missed]: `match` misses `.Flat`
  help: add an arm for `.Flat`, or a `_ ->` arm if the rest is one answer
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
line 6: error[member.absent]: `Shape` has no member `Sqare`
  help: `Shape` has `Square`, `Round`, `all`
```

### method typo

```text
let names = ["a"]
println("${names.lenght}")
```

Avra says:

```text
line 2: error[member.absent]: `List<string>` has no member `lenght`
  help: `List<string>` has `length`, `map`, `filter`, `filter_map`, `flat_map`, `take` and 36 more
```

### length call

```text
let names = ["a"]
println("${names.length()}")
```

Avra says:

```text
line 2: this is called, and it is `int` — only a fn is called
  help: name a fn here, or read the value without `(…)`
```

### while true

```text
mut n = 0
while true { n = n + 1; if n > 3 { break } }
println("${n}")
```

Avra says:

```text
line 2: error[block.semicolon]: a statement ends where its line does, with no `;`
  help: take the `;` out, and begin what follows it on a line of its own
```

### out of bounds

```text
let names = ["a"]
println(names[3])
```

Avra says:

```text
avra: out_of_bounds/src/main.av:2:9: `names[3]`: index 3 is out of bounds (length 1)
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
line 3: error[specs.unrun]: nothing runs this `spec` — a `spec` runs at the top level of a `*_spec.av` file of `tests/`, and nowhere else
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
line 3: error[specs.unrun]: nothing runs this `spec` — a `spec` runs at the top level of a `*_spec.av` file of `tests/`, and nowhere else
  help: write it at the top level of a `*_spec.av` file of `tests/`
```

### manifest key

```text
--- toml
[package]
name = "manifest_key"
verison = "0.1.0"

[bin]
name = "manifest_key"
path = "src/main.av"
---
println("hi")
```

Avra says:

```text
  help: it may give `name`, `version`, `description`, `license`, `authors`, `repository`
```

### manifest section

```text
--- toml
[package]
name = "manifest_section"
version = "0.1.0"

[binary]
name = "manifest_section"
path = "src/main.av"
---
println("hi")
```

Avra says:

```text
  help: its sections are `[package]`, `[lib]`, `[bin]`, `[dependencies]`, `[link]`, `[build]`, `[lifted]`, `[process.tools]`, `[tool]`, `[test]`, `[gate]`, `[dev]`
```

### manifest no version

```text
--- toml
[package]
name = "manifest_no_version"

[bin]
name = "manifest_no_version"
path = "src/main.av"
---
println("hi")
```

Avra says:

```text
  help: write `version = "0.1.0"`
```

### manifest none

```text
--- toml
---
println("hi")
```

Avra says:

```text
avra3: no package stands at or below `.`, so nothing was checked: name a package, or a file in one
```
