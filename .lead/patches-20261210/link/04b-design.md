# 04b: what moved since a library was laid, told by file

Over link/04, after 9d has said what its whole lists cost. An edit's work grows with the files, not the units.

## What the standing keeps, as the library was LAID
- **A hash a file**: of its `home_objects` answer.
- **ROWS**: for each unit the hash of its name and its object, 32 octets, sorted by name: 388 KB for the compiler's 12,112.
  Searched in place, never decoded.
- `<image>.units` is an answer of its own, made of the names alone, so a body edit writes nothing.

No old `home_objects` answer is kept: ROWS says all that one would.

## What moved
Each file whose hash differs, or that the library never had, is opened. Each of its units is looked up in ROWS:
- the name stands with the same object: it did not move
- the name stands with another object: it moved, and REPLACES the standing one
- the name does not stand: it is added beside

## The cases, each in the spec
| Edit | Told by | Case |
|---|---|---|
| A fn deleted | its file differs; its unit is gone, and nothing reaches the body left in the library | deleted, run; written again with another body: the new one answers |
| A fn moved between files | the new file differs; ROWS holds the name | moved as it is: nothing is linked; moved and changed: every caller, moved or not, hears the new one |
| An edit taken back | the laid hash again: the file is not opened, and the moved file is written whole | one of two taken back; both |
| A file gone, back changed | no hash now, then another | as a fn deleted |
| A unit whose home changes, no source of its own moved | the new home differs; ROWS holds the name with the same object | nothing is linked |

The last: an instance of a generic, and a closure in it, stands in the file that DEFINES the generic (`home: d.in_package()`,
std-avra `reached`), so who uses it moves no home. A unit of one name that two pieces hold is the one that does: `linked` gives it
to the piece the walk reaches first (`if !answered.has(u.id)`), and an edit elsewhere can change which that is.

## The keeper
What moved, told by file and by comparing every unit, is the same list; then the program runs as one linked whole does.
`04b-model.pl <seed> <worlds>` is the rule alone over random worlds.
