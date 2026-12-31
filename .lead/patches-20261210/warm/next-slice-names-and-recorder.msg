std-avra, std-engine: a unit is hashed by its id, and the recorder of runs is gone

`code_hashed` and `hashes_answered` take an `AvraUnitId`, sixteen octets, where they took the symbol's text. `ran.av`,
its C and its spec are deleted: nothing asked them since a question's reads are kept in its trace.

Proven: reached_spec, code_hash_spec; 294 lines fewer in all.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
