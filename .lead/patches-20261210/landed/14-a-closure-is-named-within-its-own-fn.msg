std-avra: a closure and a datum are named within the fn written around them

`~lambda<n>` and `~data<n>` counted nodes from the top of the definition, and an `impl` is one definition: a line added to its
first method renamed every closure below it, and the code of each fn that makes one moved. A name now says the node's rule and how
many of that rule stand before it in its own fn: `~lambda_arrow_0`. An edit inside a closure keeps its name.

prior: .lead/prior.sh lambda. The old compiler named one by content and turn (672e5a18, a signature edit 247 units to 4), which
renames a closure on every edit inside it; prior/d-archive2 asks for the order in the definition. This is that order, a rule at a
time, since the walk that resolves a call and the one that lowers it do not meet the same nodes.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
