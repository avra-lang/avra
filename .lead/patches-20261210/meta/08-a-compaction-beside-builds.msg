engine: a compaction runs beside builds, a segment at a time, and keeps what other compilers kept

A compaction waited until no store stood open, then wrote everything kept a second time. It now writes again only what is
kept of the deadest segments, 256 MB a step at most, leaving alone any segment under a quarter dead. A segment it copied is
listed to leave under a number each open store holds, and goes once every store that opened before it was listed has closed
and what is kept has been told again; where none stands open it goes before a fifth copy is made, so a nearly full disk can
be compacted. A store that opens later writes what it finds there again as its own, and holds the frontier it begins from
for as long as it lives. A job that stops part way leaves the rest to the next. The index is merged down to what stands, and
one that does not hold as many slots as it says is read again from the segments.

A compaction took a frontier it could not name for none at all, so the first compiler to lay frontiers another way would
have let go of all the others kept. It reads every layout it knows, the one before this one among them; each compiler tells
what it keeps in a record whose shape never changes, so a layout it does not know stands it back, as does a frontier it
cannot read, and frontiers that hold under a quarter of the answers they held last time (`--collect --less` goes on).
`--collect --tell` says each frontier and what would be kept and let go of, and does nothing.

A frontier that is gone, or whose base is, keeps nothing and stops nothing, since no run takes it up. Only a record that is a
name names: asking what a blob's hash names answered its first octets, so an object leased for a link was read as a frontier
and stood the compaction back.

An answer, a trace or an object whose file is gone is worked out again by the build that asks for it, never read as another:
a trace stands only while the store holds its answer, and a question whose own text is gone counts as moved. Measured over a
store of two programs, each binary the same octets as over the whole store:

  nothing gone        a line edited in one    264 ms    in the other    240 ms
  284 of 490 files    a line edited           504 ms                    251 ms
  every file          nothing edited        2,427 ms    a line edited   652 ms
