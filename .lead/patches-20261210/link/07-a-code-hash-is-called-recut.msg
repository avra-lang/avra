avra3: a code hash is called by name, so an edit moves one object and not every one that asks

A question's definition holds the hash of the code beneath it, and that hash stood as a constant in the object of the fn
that holds the definition. An edit moves the hash of all that reaches it, so one body edit of a library fn made 411 objects
again though no code of theirs moved.

Now a unit that asks a code hash calls a fn named by whose hash it is, and one object, `code hashes`, answers them all. An
edit makes the edited code's object and that one.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
