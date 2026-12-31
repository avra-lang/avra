std-engine: a cycle stands or falls whole, so an edit never leaves it answering as before

A question solved least over a cycle could answer after an edit as it did before it, in the process that saw the edit
and in the next. Two questions are enough: `a` reads `b`, `b` reads `a` and a way out; the way out taken away, `b` still
answered yes. It erred the other way too. Its trace kept the reads of the climb's last turn alone, and a read of a
question being checked counted as holding, so two answers could each stand on the other.

A cycle is now kept as one record: every read any turn of its climb made, and what each question on it answered. The
trace of each question names the record and nothing else. The record stands where every read outside it does, and then
every question on it is answered by it; they are let go together too. A question being checked holds nothing.

Only the outermost question of a cycle climbs. Each inner one used to climb to its own end beneath every turn of those
around it: a hundred fns each calling three others never finished. A question met again answers what the turn before
left, and whoever uses that is on the climbing question's cycle.

A frontier kept before this may hold such an answer, so its name is turned and none is resumed.

graph_spec holds random graphs under random edits to what plain code answers, in fixed worlds: none on a cycle, cycles
solved least, cycles that answer what they declare. least_spec holds every way two questions can read each other,
through every edit of one. benchmarks/engine-cycles holds 331,136 cases of two and
three questions, in a minute. unwind_spec asks it of a program: two files whose fns call each other.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
