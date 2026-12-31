std-engine: recording the code a question ran — DRAFT, waits for WARM's W3 (both move store keys)

Recording has never been on: `RAN_PACKAGE` spells "@std/engine", and a home's package is "@std.engine".
1. The name from the one place that spells it, never a second literal; a spec failing today: a program over the engine
   with `records = "ran"` names its units.
2. Measured on the compiler before it lands: run time and peak on against off, the traces' size, and how warm a build is
   by a compiler with one std-avra body changed. Over 2% on an ordinary build: say so, and propose a cheaper form.
3. `program_code`, in the patch beside this, proven on avra3: what the whole program is, named as one more unit.

MUST GO WITH IT: avra3 names its generator tools' builder by `code_hash(ran)` (04). With recording on, every code hash is
the ground, which says nothing of a program's own code: turned on alone, this would share one tool's answers between
compilers again. 04's key becomes `program_code(code_hash(ran))` in the same change.

THE SHAPE TO BUILD (WARM's finding, the lead's decision) — the patch beside this is the OLD shape, kept for its parts:
`recorded()` numbers each unit by its place and the entry names every one, so a body edit changes the entry (10,700
rows) and a new fn shifts the numbers in almost every object: it cannot live with an object a unit. Instead:
- each unit carries its own record, a static: its name and its own code's hash; the entry names nothing
- `avra_ran_enter` takes the record's address; the runtime numbers a record as it is first entered
- the records stand in a section the runtime can walk, as the census does, so a resume asks of units that never ran
- `program_code` then has no unit the entry names for it: the whole program is worked out by walking the section. A
  record's own hash leaves out WHICH marked units it calls, so the walk needs the callees too, or a body turned from
  one fn to another is the same program.
Off until WARM's units land and this shape is measured.
