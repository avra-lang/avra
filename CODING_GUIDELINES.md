# Coding Guidelines (owner's stated rules)

Extracted from the owner's own messages. Principle numbers (P1 to P17) refer to CLAUDE.md's AVRA PRINCIPLES.

## 1. Speed of feedback (top priority, repeated and escalated)

- Warm checks and builds are seconds, not minutes. Targets: warm check/build < 300 ms, fmt < 100 ms, incremental dev build < 100 ms, cold build < 30 s.
  - "Warm checks/builds < 300ms" (2026-12-01)
- A check never takes minutes. If it does, that is a defect to fix now.
  - "a check should absolutely not take 5 mins" (2026-12-02)
- No long runs. Bound every command, and kick long jobs off in the background with a check-in.
  - "no committing. no long runs. be smart and tacticle and agile" (2026-12-02)
- Scripts and long jobs print progress and carry timeouts.
  - "you need to add progress output to your script and timeouts" (2026-12-02)
- Warn before anything slow. Say what it is and how long it takes.
  - "please warn me of big things like that" (2026-12-01)
- Use saved answers. Do not recompute what the store already holds.
  - "TELL ME WHY WE DON'T USE SAVED ANSWERS" (2026-12-07)

## 2. The old compiler must not build the new one (repeated, escalated)

- Once the new pipeline exists, build and check with it. Do not fall back to the old compiler.
  - "WHy are we compiling with the old one? 5 mins?" (2026-12-06)
  - "NOOOOOo. FUCKING BUILD IT WITH THe NEW ONE. RIGHT NOW." (2026-12-07)
- Self-hosting (the new compiler compiles itself) is the top priority. Speed work comes after it.
  - "Getting avra2 self compiling is now highest priority" (2026-12-07)

## 3. Quality bar

- Beautiful, tasteful output everywhere, with no exceptions.
  - "EVERYTHING should feel and have taste. beautiful outputs. NO exceptions to that rule." (2026-12-01)
- World-class and research-grade, not "good enough". Reason from first principles and use the best known DSAs and algorithms.
  - "Is it research grade and extreme performance?" (2026-12-07)
  - "Use the best DSAs and algos." (2026-12-02)
- Maximally performant. P4 is the bar: Rust-level or better.
  - "P4 preveails!"
- Reduce complexity as far as possible. Remove unnecessary checks and old ways of doing things.
  - "Reduce as much complexity as you can" (2026-12-01)
- Consolidate and centralize. Keep one definition per concept.
- Use every core. Use parallel processing wherever it is possible.
  - "Use parallel processing where you can." (2026-12-01)
- Memory is the blocker to parallelism. Measure it and fix it.
  - "Now let's talk about memory. That's the blocker to parallelism." (2026-12-07)
- Errors are world class. Red-team every new feature.
  - "keep the errors WORLD class. red team it." (2026-12-01)

## 4. Declarative, derived, data-driven

- Be declarative. Be derived. Be data-driven, wherever possible.
  - "ideally this is as data driven, declarative, and beautiful/ergonomic as possible." (2026-12-01)
- Prefer traits, impls, and components to free functions.
  - "use traits as MUCH as possible for things like this. As well as derives." (2026-12-04)
  - "I would prefer not to have functional code if possible and use impl." (2026-12-02)
  - "Remember to use impl over functional stuff" (2026-12-01)
  - "Use components/impls wherever you can. THey're our friend." (2026-12-02)
- Keep interfaces very clean DX. Commands and APIs should be simple and beautiful.
  - "I want the commands to be beautiful, simple, easy to work with." (2026-12-01)
- Use the language's own features. Code should use all of Avra's language features.
  - "The code is beatifuol and uses all of Avra's language features" (2026-12-01)
- Dogfood the language. Every idiom we discover becomes a rule or a pattern to register.
  - "Yes to all dogfooding ideas" (2026-12-03)

## 5. The store, queries, and no rework

- One store. Nothing new is a cache, and nothing reinvents a store or cache. Use the official store and its standard doors.
  - "that's the official store right? Not an extra one?" (2026-12-01)
  - "so we don't reinvent stores and caches, can you make sure that's in memory and Claude.md" (2026-12-01)
- Absolutely no rework. Each answer is computed once and reused.
  - "absolutely no rework." (2026-12-02)
  - "There is not a SHRED of rework done in the new pipeline" (2026-12-01)
- Everything is a database query. Check the typing and pipeline stages too.
  - "are we still doing everythign as database queries?" (2026-12-05)
- Make the store take typed keys. Use sealed functions to mint them, and type aliases so raw strings cannot pass.
  - "Then any of the store only takes that type alias to prevent issues like this in the future." (2026-12-01)

## 6. Types, names, and aliases

- Use type aliases throughout. Do not type with bare int or string.
  - "please remember to use type aliases throughout so we don't type with basic int, string, etc." (2026-12-01)
- Prefix types and names, because the naming is getting confusing.
  - "can we start using proper prefixes? Our types/naming is getting really confusing." (2026-12-02)
- No underscore suffixes. Capitalize, as the language does.
  - "what is this undescore suffix? it's really ugly. can we not just Capitalize?" (2026-12-04)
- Names must be precise and descriptive. Avoid vague words such as "code".
  - "Code could mean anything. chunk_object instead of code?" (2026-12-02)
- Identities are typed ids, never strings.
  - "identities as strings. Let's fix those too" (2026-12-02)

## 7. No string matching or string manipulation

- Remove string matching wherever possible. Keep it only when it is explicitly needed.
  - "Let's remove all string matching as much as posisble, unless explicitly needed" (2026-12-02)
  - "no string matching!" (2026-12-04)
- Do not parse text to get structure. Import it or wrap it.
  - "this shouldn't be coming from string manipulation." (2026-12-01)
  - "Why not import and wrap somehow?" (2026-12-01)

## 8. Duplication and simplicity

- Centralize and DRY. Find every instance of a pattern and migrate all of them.
  - "Additionally do EVEN MORE aggressive centralisation and drying" (2026-12-01)
- One way only. There must be a single path for each job.
  - "I want there to only be ONE way for C to get used. I dont' want any other paths/doors." (2026-12-01)
- Remove dead code, old commands, and cruft. There are no sacred cows.
  - "There are no sacred cows." (2026-12-02)
- Always look for the central solution. When a mistake happens, ask first where the ONE place is that every case passes
  through, and fix it there, so the mistake cannot recur anywhere; a fix at the one site where it was seen leaves every
  other copy broken. Where no such place exists, the missing place is the defect: make it, then move every copy onto it.
  - "Always look for a central solution" (2026-12-13)
  - Instance: two test runs that compiled nothing read as a pass twice in one night, because each job read test logs
    with its own grep. The fix was one verdict reader (`.lead/bin/verdict.sh`) every job uses, not a better grep.

## 9. Fix paper cuts properly

- For each paper cut: fix it, find every place it applies, migrate them all, and add a rule or idiom so it cannot recur.
  - "For each one, fix it, find EVERY example of where that applies in the compiler and migrate it, and do so by adding a new law/rule/idiom." (2026-12-03)

## 10. Design discipline

- Design first, build second. Show the design before implementing it.
  - "let's design this first rather than build it" (2026-12-01)
- Every design names its data structures and algorithms, their cost (time and memory, in terms of the input), and the best known
  technique from the literature for the problem with its source, and says why it is that one or better. A design that cannot
  name the research-grade answer is not ready.
  - "remember to focus on RESEARCH grade DSAs" (2026-12-14)
- Do not bake in bad decisions. Test each choice against first principles before committing to it.
  - "I don't want to bake in decisions here that suck because of the engine or compoiler code." (2026-12-02)
- Go slowly, one file at a time, and be deliberate about each design.
  - "Let's do this one file at a time." (2026-12-02)
- Put deferred items ("warts") at the end of the doc, each with a short name.
  - "mark those warts at the end." (2026-12-02)

## 11. Verification and tests

- Run the full suite before calling work done.
  - "once you're fully done, run the suite." (2026-12-01)
- Tests are fast. Test speed is a feature.
  - "I am concerned about test speed however" (2026-12-01)
- Use spec, given, and then. Keep test files free of imports of std.test. It is a special case.
  - "i don't want to import std.test in test files. It should be a special case somehow" (2026-12-01)
- Use /review-round aggressively after a batch. Clean and beautify.
  - "Do a /review-round aggressively." (2026-12-01)

## 12. Process and tooling

- No make and no Python. Use wisp for compiler tooling and avra for user-facing CLI.
  - "No make anywhere" / "No python anywhere" / "Use wisp project for compilerspecific tooling" (2026-12-01)
- Do not commit unless asked. Commit only when asked, and split commits by relevant change.
  - "no committing." (2026-12-02)
  - "Also commit in relevant commits for your changes. Multiple" (2026-12-02)
- Do not delete old worktrees. Clean build and cache directories when asked.
  - "Don't delete old work trees, but definitely clean the build/caches." (2026-12-01)
- Clean up after yourself. Leave no leftover scratch assets or uncommitted debris.
  - "make sure you cleanup your work and have a running list of these devisions" (2026-12-05)
- Keep a running todo list in the doc, and track sequence on the todo tool.
  - "Can you also use the todo feature so i can keep track of the sequence" (2026-12-01)
## 13. Communication

- Explain in plain language when asked, with layman-level clarity. Use code examples.
  - "CNA you explain it in layman's pelase" (2026-12-03)
- Say which compiler or tree a timing came from. Old and new pipeline numbers must not be mixed.
  - "this is all profiling on the old build right?" (2026-12-02)

---

Source: N = 306 owner-typed messages (2026-11-30 to 2026-12-08), extracted from transcript 3ef563ac-3648-4b44-afac-961495b2ebb7 by the jq filter at /private/tmp/claude-502/s/001306004618/scratchpad/guidelines/human.jq (output: .../guidelines/human_messages.txt).

## 14. Static analysis: Avra code is a database (a selling point)

- The program is a database: every fact the compiler learns (definitions, signatures, calls, reads, types, fields, keys,
  answers) is a row in the store, indexed, and any tool can ask it ("fns taking X", "types with field Y", "questions
  reading a whole module"). A check is a query over those rows, never a separate walk or a grep.
  - "It's really important that we can actually USE the premise of 'Avra code is a database' properly." (2026-12-14)
- Look for waste statically, before anything runs, and keep looking: every inefficiency found by measuring is asked "what
  query over the rows would have found this?", and that query becomes a rule `avra check` runs. Measuring finds the first
  instance; the rule finds every other one.
  - "continue to regularly look for ways to speed up checks with static analysis" (2026-12-14)
- Static analysis is one of Avra's selling points: its rules are declarations, its findings name the law and the fix, and
  it runs on every check, warm, in milliseconds.
  - "Static analysis needs to be one of Avra's selling points" (2026-12-14)

## 15. A language feature is one component, in one place

- Every language feature of the compiler (avra3 included, never only the old one) is a directory of its own holding
  everything it is: its grammar, its typing, its lowering, its members, its refusals and its specs. The compiler
  assembles features by collection; no stage file holds a feature's rules side by side with others'.
  - "the entire compiler is using derived data and components for all language features right? ... YES HOW DID WE LOSE
    THAT" (2026-12-14)
- A feature reads as a SPEC, not a procedure: its grammar, typing rules (constraints over rows), members, lowering
  patterns and refusal voices are declarations the compiler assembles and runs; imperative code stays only where no
  declaration can say it, and the feature names why.
  - "I want this code to be INCREDIBLY declarative" (2026-12-14)
- A rule a reviewer can't check rots: the layout is held by a check (a stage file holding a feature's rule is refused),
  not by review.
- A source file of the compiler or its tools that holds over 1,000 lines never grows: a branch that adds to one moves as
  many lines out of it. Its specs are held the same. The files a package keeps outside `features/` grow together only where a
  commit says so, `Stage-lines: <package> +<lines> | <why>`. `wisp2 land --row` says both before anything runs, and
  `./wisp2 land <task> --growth <commit>...` in seconds.

## 16. Errors are first-class and world class

- An error is part of the language, held to Elm's and Rust's bar and above: what went wrong, exactly where (with the
  related places labelled), the law it breaks in plain words, and a fix that applies cleanly. One mistake, one error.
  The structured form (kind, spans, fixes) is the source; the terminal text is a projection.
- Every error is a row in its feature's voices table with a witness, a golden rendering, help, and a checked fix where
  the law allows; nothing lands without them.
  - "make sure the errors are world class. that's a first class citizen of Avra." (2026-12-14)
