std-engine: an edit is told up by the graph of reads and settled down by it, no trace read back

What a process knows is one graph: each question a place, with what it answered, what it read and who read it. The graph
a build resumed lies in columns, read where the store keeps them; what the process learned stands over them. An input
that moves puts what rests on it in doubt and lets go of none of it. A question in doubt is settled by its own reads, in
the order it made them: where each answers as it did it stands, and no trace and no blob is read. The first that answers
otherwise ends it, and then its traces are asked, or its body.

WHAT STANDS READ ONLY WHAT STANDS. What moved tells all that read it the last time each was answered; a read a question makes
no more is passed over, its edge left in the columns. What is answered over a read that does not stand is not held. A cycle is
learned as one, and its record stands only where every read outside it does and none of its questions: else it is solved again
whole. So nothing holds itself up by way of others, which is how three forms before this one answered 1 for 0, one world in
some 5,000: a cycle was doubted by its own old record, and a question answered over it was held all the same.
A question let go of by its last asker is dead only once no question is being worked out.

AN EDIT, the compiler's tree, 3 cores, a store of each's own; the compiler before, then this one. MB is what the build held.

  over an empty store    197 -> 181 s            4,059 -> 2,960 MB    its store 1,024 -> 1,021 MB
  nothing changed        0.05-0.11 -> 0.09-0.10 s
  a body                 1.9 -> 0.35-0.55 s      251 -> 68 MB
  a body a tool runs     5.8 -> 0.97-1.09 s      858 -> 97 MB
  a fn added             9.6 -> 5.1-6.4 s        1,070 -> 355 MB

The last four are over the store every lane shares for this one, over one of its own for the one before; over its own this one took
0.8 s and 4.7 s for the last two. 140 lines by turns: a fn's body 183-205 ms against 196-214, a parameter 226-240 against 228-238.

THE GRAPH, the compiler's: 316,593 questions, 3.26 M reads at 12 octets. Half are of `layer_entry` (1.60 M); every one of them moved
is told up in 115 ms, every `head_in` (182,313 reads) in 28 ms. 76 cycles, the largest of 3 questions.

AN INPUT NOTHING TOLD OF (no stamp, no pin) is asked before what read it is put in doubt, and only one that answers otherwise
puts it there: five of them cost an unchanged build 0.3 s, 88 questions settled for nothing. small_graphs_spec's case fails
without it.

WHAT THE END LEAVES UNKEPT: nothing. The columns stand in the store already, so an edit keeps their name, what it learned
over them, what is in doubt still, each input's stamp and each package's place. The next build finds the frontier by the
program's name, maps the columns it names and lays the rest over them. Once what was learned passes a quarter of the
columns' questions the graph is laid anew, which is the 1.5 s of a whole build, so that build pays it and the next do not.
Answers and traces are kept as each is worked out, before and after this alike.

A WRONG ANSWER BEFORE THIS ONE, mended: a question its last asker dropped was let go of while one that had read it was
still being worked out; its rows were lost, and stayed lost when it was asked again. rows_spec's three cases fail there.

PROOF. small_graphs_spec walks every graph of 2 and 3 questions through 24 edits, each answer held to plain code and the graph to
that law; the form before broke the law in over 1,500 walks of 15,176 and answered wrongly in 4. The eight random worlds that
were wrong are cases of graph_spec. Beside them the known seeds and 2,500 fresh
worlds: no wrong answer. The compiler before built this one but for the
untold input; that one built this, and this built itself over the shared store and over an empty one: one file,
ba45e94b5dfe.

STILL WRONG, ticket avra-8sb5.10.347, mended by the patch after this: a question asked from outside may lose its rows where what it asks no more
leads back to it (70 of 66,584 walks), its answer right. An input whose question goes missing while the frontier is taken up leaves
what read it standing.

`audited` works again what stood by its reads too, not what its trace found alone: 400 answers after each of the three
edits taken back, none wrong.

A frontier kept in an older form is taken up by no build, so the first after this one answers from its traces. A
compaction reads it still, so what it holds stands for the compilers that kept it.

prior (.lead/prior.sh: graph, reads, columns, readers, suspect, audited, cycle, least): the old compiler's graph was 70,015 questions and
5.31 M edges at 74 octets an edge, in memory and laid out anew each run (DBM:41-47, 79-85); readers as flat columns was
planned from it (FRONT:908-946), and this is that. Its keys read from names, not from lists of inputs (10_17_KEYPARTS), avra3
has. "A suspect list alone gives no time while the rest is walked" (items-kept.md:180): the walk over traces goes here too.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
