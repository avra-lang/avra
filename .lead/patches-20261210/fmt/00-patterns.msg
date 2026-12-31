std-avra: a pattern is read once and asked whole, so no seat takes a value its pattern refuses

`match`, a `let` with its `else`, `is` and the arm guard each lowered patterns their own way, and what they could not
ask they took as true: of 580 answers, 60 were wrong.

- patterns.av reads a pattern into one form, `AvraPat`: what it asks and what it binds. Each node that reads as one
  answers the trait `AvraPatterned`. Coverage reads the same form.
- One lowering asks it (`takes`) and binds it (`binds_names`), total over every kind at every depth: a variant, a
  record, a list with both its ends, a literal, an `or`, a name, a present name.
- A record pattern stands after `is`, in a list, and in an `or`; the rule `either` says so without two ways to read it.
- A name a `let` takes out of a value is seen only past that `let`: `let [v?, ..] = v else { … }` reads the value
  outside, where it read itself and crashed.
- A name an `or` binds is read in each alternative alone, and bound once past them all: read beside the others, it left
  each of them bound inside one alternative.
- A pattern that takes everything asks nothing: the constant `true` and its empty branch are gone from an arm's code.

27 kinds in 4 nestings and 4 seats are cases of patterns_spec; avra3's patterns_spec runs what they answer.

A payload of an enum over a type is laid out as its seat: `Result<int?, string>.Ok(null)` read back as 0, and
`Result<P?, string>.Ok(P { … })` as null, each boxed as it came. payloads_spec runs a nullable number, text and record, a
failure, and an enum of the program's own. avra-8sb5.10.307, avra-8sb5.10.320.

prior (pattern, payload, coverage): a-compiler3 names a binder over a payload that may be absent, which payloads_spec holds;
c-root2 has `or` over one slot as this defect; e-lead1 wants string patterns with holes judged by coverage, left for when
those patterns exist.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
