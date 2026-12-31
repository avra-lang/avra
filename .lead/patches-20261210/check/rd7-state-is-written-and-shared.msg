std-avra: a `state` binding is written, and every lambda that reads it shares it

A `state` in a fn was lowered as a `let`: its own writes were refused, a method that writes its receiver could not be called on
it, it filled no `mut` seat, and a lambda that read it could not write it.

ONE RULE. A `state` binding stands in a one-slot box, as a `Cell`'s value does, and the body holds the box by the name. A read
reads the slot, a write writes it, a path from it opens what stands in the slot. A lambda carries the box and not the value, so
the fn, each lambda and a lambda inside one read and write one value, and it outlives the fn. `names_written` is the one question
of whether a bare name may be written: a `mut` binding's cell or a `state` one's box.

LENT TO A SEAT THAT WRITES, IT IS REACHED BY NOTHING ELSE WHILE THE CALL RUNS (MEANING 137, 231). A lambda carries the box, so:
 - seen here, refused: a lambda written in the call or named by a binding of the body, beside a seat that writes through the
   `state` it carries, in `exclusive`'s own words;
 - not seen, stopped: a lambda out of a record, a list or a seat. A truth after the value in the box says it is lent, set as the
   call starts and taken back as the frame the call stands in ends: an answer, a `fail`, a `?`, an unwind; a trap takes it back in
   a cleanup region, so a `contained` run leaves nothing lent. A read or a write then stops the program: "`a` is read while a
   call writes it".
Only a `state` that a lambda carries AND a call lends has the truth; it is tested in the lambdas that carry it, and in its own
body where a lambda lends it. Every other `state` is as if the law were not there.

A `mut` binding is as it was: a lambda carries its value as it stood, and writes none of it.

prior: `sh .lead/prior.sh exclusive`: MEANING 137 is the law this extends; `?.f(x)` skips it (MEANING 142), still open here.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn


