std-engine: keeping a frontier looks each reader up, never scans for it

Keeping a frontier asked of every reader a process learned whether the one
it resumed knew it, by scanning that one's list: 30,000 readers of one
question cost 900 million compares, twice. A table answers it now.

100,002 questions, 889,001 reads, an edit whose reader answers alike, the
two binaries in turn twice: 4.9-5.1 s -> 2.3 s, its keeping 3.4-3.6 s ->
0.85 s; memory as it was, 570 MB.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
