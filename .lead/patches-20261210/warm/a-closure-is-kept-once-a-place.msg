std-syntax: where a place of the network leads is worked out once a place, and no closure is written out on a stack

A decision's state kept its closure: every configuration it reaches reading nothing, each on its own stack. Now a state
is only the configurations a token moved into. Where a place leads reading nothing is kept once a place, by the token
read, and set on a stack only for the token met. FRONT_END §21 says so; nothing of the predictor's answers changes.

- Every one of the repository's 3,834 files reads to the same tree: cells, notes and labels, 57 of them broken, octet
  for octet (trees-new.lines, trees-old.lines, treeall.out). The whole pass: 9.5 s to 6.0 s.
- 138 files in one process, no grammar check (learn-before.out, ltall.out): 1,577 ms to 1,258 ms; peak 452 MB to
  141 MB; stacks 1,256,863 to 780,645; the same 19,181 states and 28,245 steps.
- A print only ever says no: where two agree the stacks themselves are compared. 138 files: 19,511 asked, 3,847 compared,
  243 met, 1.22 s. Two stacks built to share a print (Thue-Morse, 2,048 returns) are a case, and it fails where a print
  decides. With the multiplier 1 the spec passes and all 3,834 files read the same (lcount.out, lcount2.out).
- Where two stacks meet: 3 new cases in predict_adversarial_spec. Judging a meeting by state alone, by any way met,
  by the last branch, or never, each fails the spec or is refused at compile (lpred.out).
- std-syntax: 36 spec files green (ltspecs/all), and Avra's grammar passes its own check at compile.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
