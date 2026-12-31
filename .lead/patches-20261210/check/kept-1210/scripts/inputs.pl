use strict; sub ed{my($f,@p)=@_; local $/; open my $h,'<',$f or die $f; my $t=<$h>; close $h; while(@p){my($a,$b)=splice @p,0,2; my $n=()=$t=~/\Q$a\E/g; die "$f: $n of: $a" if $n!=1; $t=~s/\Q$a\E/$b/} open $h,'>',$f; print $h $t}
ed('std-engine/src/frontier.av',
"use \@std.time.{wall_secs}
","use \@std.time.{wall_secs}
use this_run.{THIS_RUN}

/// What the answers of a frontier stand on: the key of each input they read, and where each package lay. What one run
/// alone answers is none of it.
export type EngineInputs = { keys: List<EngineHash>, places: List<EnginePlacement> }
",
"\@Encoded
type EnginePlacement =","\@Encoded
export type EnginePlacement =",
"    /// The frontier kept as the blob `h`.
    fn frontier_saved(",
"    /// What the frontier `name` of the program at `root` stands on, whichever process kept it, as `kept_frontier` left it
    /// last: an input whose answer was that nothing stands there among them. None where none was kept, or an input of it
    /// is no question this store can tell.
    fn frontier_inputs(name: string, root: string? = null) -> EngineInputs? {
        self.store.refreshed()
        let saved? = self.named_blob(frontier_key(frontier_named(name, root))) else { return null }
        let top? = viewed(saved).ok() else { return null }
        let inputs? = EngineFrontier.inputs_in(top).ok() else { return null }
        let places? = EngineFrontier.places_in(top).ok() else { return null }
        let asked = [self.question_known(s.key) for s in inputs]
        if asked.any(it == null) { return null }
        EngineInputs { keys: [s.key for i, s in inputs if asked[i]!.query != THIS_RUN], places: places }
    }

    /// The frontier kept as the blob `h`.
    fn frontier_saved(");
ed('std-engine/src/files.av',
"/// The text of the file at `at`","/// The text of the file at `at`") if 0;
ed('std-avra/src/generated.av',
"    /// The code each of the calls handed over reaches in a tool, as one hash each: none for a call whose tool does not
    /// stand.
    codes: fn(List<AvraToolCall>) -> List<string?>,
}
","    /// What the build of a tool says of each of the calls handed over: none for a call whose build said nothing.
    codes: fn(List<AvraToolCall>) -> List<AvraCodeSaid?>,
}

/// What a tool's build says of a call: the code it reaches, as one hash — none where its source is refused — and the key
/// of each input the build stands on, which the maker's own engine asks again.
export type AvraCodeSaid = { code: string?, inputs: List<EngineHash> }

/// What is said of a call run in this process, whose generators are this compiler's own: no input moves them.
export fn said_here(_c: AvraToolCall) -> AvraCodeSaid? { AvraCodeSaid { code: \"\", inputs: [] } }
",
"codes: (calls) -> calls.map((_c) -> null) }","codes: (calls) -> calls.map(said_here) }",
"/// A runner that answers each ask alone by `one`, and says no call's code.","/// A runner that answers each ask alone by `one`, in this process.",
"    /// The code the call reaches in a tool, as one hash: worked out again where a written file of a package its tool may
    /// read moves, and the hash it was where that moved nothing the call reaches — no line's place among what it says.
    /// Where no tool says it, what those files hold.
","    /// The code the call reaches in a tool, as one hash: worked out again where an input its tool's build stands on moves,
    /// and the hash it was where that moved nothing the call reaches — no line's place among what it says. Where the
    /// build refuses the tool's source, what those inputs answer.
",
"    /// `said`, else what the written files its tool may read hold: both read alike, so what is kept reads the same files.
    fn code_or_read(said: string?) -> string {
        let read = AvraPackage { name: self.generator.module.package }.tool_print()
        said ?? read
    }
","    /// The code `said` says, or what its inputs answer: both read alike, so what is kept stands on the same inputs. Said
    /// nothing, it is asked again by the next run.
    fn code_or_read(said: AvraCodeSaid?) -> string {
        let s? = said else {
            not_kept()
            return \"\"
        }
        let read = inputs_print(s.inputs)
        s.code ?? read
    }
",
"fn code_settled(said: string?) {","fn code_settled(said: AvraCodeSaid?) {",
"/// The code each of `calls` reaches, worked out by one run","/// What each input of `keys` answers, as one print: asked here, of this machine's files by package and path.
\@question
fn inputs_print(keys: List<EngineHash>) -> string {
    let e = in_force()
    let answers = [if q == null { gone(k) } else { e.asked_hash(q!) } for k in keys for q in [e.question_known(k)]]
    hash(answers.map(it.spelled()).join(\"\\n\").bytes()).spelled()
}

/// What stands for an input the store no longer tells, `k`: the answer is this run's alone.
fn gone(k: EngineHash) -> EngineHash {
    not_kept()
    k
}

/// The code each of `calls` reaches, worked out by one run",
);
{local $/; my $f='std-avra/src/generated.av'; open my $h,'<',$f; my $t=<$h>; close $h;
$t=~s{    /// What the written files a tool running this package's generators may read hold.*?\n    \}\n\n}{}s or die 4; open $h,'>',$f; print $h $t}
ed('avra3/src/generators.av',
"    AvraAsked,","    AvraAsked,") if 0;
ed('avra3/src/generators.av',
"    AvraToolCall,\n","    AvraCodeSaid,\n    AvraToolCall,\n",
"    fn codes(calls: List<AvraToolCall>) -> List<string?> {","    fn codes(calls: List<AvraToolCall>) -> List<AvraCodeSaid?> {",
"        let builds = self
            .built_as(
                [self
                    .planned_as(
                        calls_program(own),
                        [packages[i]],
                        own.map(it.generator.name).distinct().join(\", @\"),
                        [CODES],
                    ) for i, own in held],
            )
        let said = [codes_said(build) for build in builds]
        calls
            .map(
                (c) -> {
                    let at = packages.index_of(package(c))
                    said[at].get(held[at].index_of(c))
                },
            )
    }
","        let plans = [self
            .planned_as(
                calls_program(own),
                [packages[i]],
                own.map(it.generator.name).distinct().join(\", @\"),
                [CODES],
            ) for i, own in held]
        let said = [self.codes_said(plans[i], build, held[i].length) for i, build in self.built_as(plans)]
        calls
            .map(
                (c) -> {
                    let at = packages.index_of(package(c))
                    said[at][held[at].index_of(c)]
                },
            )
    }

    /// What the build `b` of the tool planned as `p` says of each of its `calls` calls: the code each reaches, a line each,
    /// none where the tool's source is refused, beside what the build stands on; nothing where it stopped.
    fn codes_said(p: ToolPlan, b: ToolBuild, calls: int) -> List<AvraCodeSaid?> {
        let none: List<AvraCodeSaid?> = (0..calls).map((_i) -> null)
        let codes = match b {
            .Standing(said) -> said.split(\"\\n\"),
            .Refused(_) -> [],
            .Stopped(_) -> { return none },
        }
        let inputs? = stood_on(p) else { return none }
        (0..calls).map((i) -> AvraCodeSaid { code: codes.get(i), inputs: inputs })
    }
",
"/// The code each call reaches, as the build `b` of their tool says them, a line each: none where it ended short.
fn codes_said(b: ToolBuild) -> List<string> { match b { .Standing(said) -> said.split(\"\\n\"), .Refused(_) or .Stopped(_) -> [] } }
","/// The key of each input the build planned as `p` stands on, as the frontier it kept in the machine's store says, each
/// package it read placed here where none is; what the tool's own package holds is its maker's to write, so no input. None
/// where it kept none.
fn stood_on(p: ToolPlan) -> List<EngineHash>? {
    let dir? = p.dir() else { return null }
    let e = in_force()
    let stood? = e.frontier_inputs(BUILT, absolute(dir)) else { return null }
    let placed = e.placements().map(it.package)
    for at in stood.places { if at.package != TOOL && !placed.contains(at.package) { e.place(at.package, at.dir) } }
    stood.keys.filter((k) -> !e.input_in(k, TOOL))
}
",
"    Ready(command: Command, refusal: string, named: string)","    Ready(command: Command, refusal: string, named: string, dir: string)",
"                refusal,
                named,
            )
    }","                refusal,
                named,
                dir,
            )
    }",
"match self { .Ready(command, _, _) -> command, .Ended(_) -> null }
    }
","match self { .Ready(command, _, _, _) -> command, .Ended(_) -> null }
    }

    /// Where the tool's package lies; none where it ended before one was written.
    fn dir() -> string? {
        match self { .Ready(_, _, _, dir) -> dir, .Ended(_) -> null }
    }
",
".Ready(_command, refusal, named) -> match ran","    .Ready(_command, refusal, named, _dir) -> match ran",
"name = \\\"avra-tool\\\"","name = \\\"\${TOOL}\\\"",
"/// The word that asks for the code hash","/// The package a tool's program is.
const TOOL: string = \"avra-tool\"

/// What a build keeps between runs, its frontier in the machine's store: one per program, kept by where it stands.
export const BUILT: string = \"build\"

/// `dir`, from the root where it is relative: how a build and who reads its frontier both name where it stands.
export fn absolute(dir: string) -> string { if dir.starts_with(\"/\") { dir } else { joined_path(env(\"PWD\") ?? \".\", dir) } }

/// The word that asks for the code hash",
);
ed('avra3/src/main.av',
"use generators.{CODES, STD_ROOT, runner}","use generators.{BUILT, CODES, STD_ROOT, absolute, runner}",
"/// `dir`, from the root where it is relative.
fn absolute(dir: string) -> string { if dir.starts_with(\"/\") { dir } else { joined_path(env(\"PWD\") ?? \".\", dir) } }

","",
"/// What a build keeps between runs, its frontier in the machine's store: one per program, kept by where it stands.
const BUILT: string = \"build\"

","",
"    let said? = me.codes_asked(entry) else { fail me.program_refused(entry).join(\"\\n\") }
","    let said? = me.codes_asked(entry) else {
        let why = me.program_refused(entry).join(\"\\n\")
        if !why.is_empty() { refusal_told(why) }
        fail why
    }
");
ed('std-avra/src/tests/generated_spec.av',
"            asks.map(answer)
        },
        codes: (calls) -> calls.map((_c) -> null),","            asks.map(answer)
        },
        codes: (calls) -> calls.map(said_here),",
"per_ask, tool_entry}","per_ask, said_here, tool_entry}",
"AvraRunner, generating,","AvraRunner, generating,",
"        codes: (calls) -> calls.map((_c) -> said.get()),","        codes: (calls) -> calls.map((_c) -> AvraCodeSaid { code: said.get(), inputs: [file_text_key(GEN_FILE)] }),",
".buffered(EnginePlace.Package(\"\@q.gen\").at(\"src/gen.av\"), \"\${GEN_TEXT}\\nfn more() -> int { 1 }\\n\")",".buffered(GEN_FILE, \"\${GEN_TEXT}\\nfn more() -> int { 1 }\\n\")",
"/// What `app` asks its generators again once","/// The file `\@q.gen` is written in.
const GEN_FILE: EngineLocation = EngineLocation { place: EnginePlace.Package(\"\@q.gen\"), path: \"src/gen.av\" }

/// What `app` asks its generators again once",
"where no tool says that code, any edit to what its tool may read asks it again","where its tool's source is refused, an edit to an input its build stands on asks it again",
"AvraGeneratorAsk, AvraGenerated, AvraRunner","AvraCodeSaid, AvraGeneratorAsk, AvraGenerated, AvraRunner",
);
