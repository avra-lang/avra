sub ed { my($f,@p)=@_; local $/; open F,"<",$f or die $f; my $t=<F>; close F; while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; die "$n in $f: $a" unless $n==1; $t=~s/\Q$a\E/$b/; } open F,">",$f; print F $t; close F }
ed("std-avra/src/meta_literal.av", "export enum AvraSiteSeat {", "\@Encoded\nexport enum AvraSiteSeat {");
my $g="std-avra/src/generated.av";
ed($g,
"export type AvraRunner = { run: fn(List<AvraGeneratorAsk>, List<AvraGeneratorAsk>) -> List<AvraGenerated> }",
"export type AvraRunner = {
    run: fn(List<AvraGeneratorAsk>, List<AvraGeneratorAsk>) -> List<AvraGenerated>,
    /// The code each of the calls handed over reaches in a tool, as one hash each: none for a call whose tool does not
    /// stand.
    codes: fn(List<AvraToolCall>) -> List<string?>,
}",
"/// A runner that answers each ask alone by `one`.
export fn per_ask(one: fn(AvraGeneratorAsk) -> AvraGenerated) -> AvraRunner { AvraRunner { run: (asks, _known) -> asks.map(one) } }",
"/// A runner that answers each ask alone by `one`, and says no call's code.
export fn per_ask(one: fn(AvraGeneratorAsk) -> AvraGenerated) -> AvraRunner {
    AvraRunner { run: (asks, _known) -> asks.map(one), codes: (calls) -> calls.map((_c) -> null) }
}",
"settled under it — asked again when its generator's package or `\@std.meta` moves; nothing where no runner stands.",
"settled under it — asked again when the code its call reaches moves; nothing where no runner stands.",
"    /// Whether a runner stands, having read what its generator is made of — its package's written files and
    /// `\@std.meta`'s: what `made` reads before any tool runs, wherever its answer is made.
    fn makers_read() -> bool {
        if !generators_run() { return false }
        for p in [self.package, META].distinct() { let _ = AvraPackage { name: p }.written_print() }
        true
    }",
"    /// Whether a runner stands, having read the code its call reaches: what `made` reads before any tool runs, wherever
    /// its answer is made.
    fn makers_read() -> bool {
        if !generators_run() { return false }
        let _ = call_of(self)?.code()
        true
    }",
"    let known = asks.distinct_by((a) -> AvraGeneratorAsk_made_question(a).key().spelled())
", "    let known = asks.distinct_by((a) -> AvraGeneratorAsk_made_question(a).key().spelled())
    codes_ahead(calls_made(known))
",
"impl AvraPackage {
    /// What each generator the file `file` asks makes,",
"impl AvraToolCall {
    /// The code the call reaches in a tool, as one hash: worked out again where a written file of a package its tool may
    /// read moves, and the hash it was where that moved nothing the call reaches — no line's place among what it says.
    /// Where no tool says it, what those files hold.
    \@question
    fn code() -> string { self.code_or_read((ctx.generating!.codes)([self]).first() ?? null) }

    /// `said`, else what the written files its tool may read hold: both read alike, so what is kept reads the same files.
    fn code_or_read(said: string?) -> string {
        let read = AvraPackage { name: self.generator.module.package }.tool_print()
        said ?? read
    }

    /// `code` settled as what a tool over many calls said, `said`.
    fn code_settled(said: string?) {
        in_force()
            .settled(AvraToolCall_code_question(self), () -> AvraToolCall_code_answer(self.code_or_read(said)))
    }
}

/// The code each of `calls` reaches, worked out by one run before any is read: those that do not stand.
fn codes_ahead(calls: List<AvraToolCall>) {
    in_force().defined(AvraToolCall_code_definition())
    let open = calls.filter((c) -> !in_force().stands(AvraToolCall_code_question(c)))
    if open.is_empty() { return }
    let said = (ctx.generating!.codes)(open)
    for i, c in open { c.code_settled(said.get(i) ?? null) }
}

impl AvraPackage {
    /// What the written files a tool running this package's generators may read hold, as one print.
    \@question
    fn tool_print() -> string {
        hash(
            [self.name, META]
                .distinct()
                .flat_map((p) -> AvraPackage { name: p }.reached_written([AvraPart.Package]))
                .distinct()
                .sorted()
                .map((p) -> \"\${p} \${AvraPackage { name: p }.written_print()}\")
                .join(\"\\n\")
                .bytes(),
        )
            .spelled()
    }

    /// What each generator the file `file` asks makes,",
"export const TOOL_ASKS: string = \"AVRA_TOOL_ASKS\"
", "export const TOOL_ASKS: string = \"AVRA_TOOL_ASKS\"

/// The variable naming the file a tool writes the code each of its calls reaches to, a line each: one it names none by
/// reads its asks.
export const TOOL_CODES: string = \"AVRA_TOOL_CODES\"
",
"/// the same program asked again.
export fn tool_program(known: List<AvraGeneratorAsk>) -> string { calls_entry(calls_made(known)) }
",
"/// the same program asked again.
export fn tool_program(known: List<AvraGeneratorAsk>) -> string { calls_program(calls_made(known)) }
",
"type AvraToolCall = {", "\@Encoded
export type AvraToolCall = {",
"type AvraGeneratorNamed = {", "\@Encoded
export type AvraGeneratorNamed = {",
"/// The program over the calls `calls`: it reads its asks one at a time, hands the runtime the types an ask's site reaches
/// and the fns its annotations name, and writes what its call answers before it reads the next.
fn calls_entry(", "/// The program over the calls `calls`: asked their codes, it writes the code hash of each; else it reads its asks one at a
/// time, hands the runtime the types an ask's site reaches and the fns its annotations name, and writes what its call
/// answers before it reads the next.
export fn calls_program(",
"Type, Variant, asks_in}\",\n        \"use \@std.errors.{Loc}\",\n        [generator_import", "Type, Variant, asks_in, code_hash}\",\n        \"use \@std.errors.{Loc}\",\n        [generator_import",
"        \"let written = read_text(env(\\\"\${TOOL_ASKS}\\\")!) catch e -> {\",
        \"    avra_trap(e.describe().message)\",
        \"    \\\"\\\"\",
        \"}\",
        \"let asks = asks_in(written)\",
        \"while asks.more() {\",
        \"    let ask = asks.next()\",
        \"    answered(ask.made, ask.refused, made(ask))\",
        \"}\",
",
"        \"fn asked(at: string) {\",
        \"    let written = read_text(at) catch e -> {\",
        \"        avra_trap(e.describe().message)\",
        \"        \\\"\\\"\",
        \"    }\",
        \"    let asks = asks_in(written)\",
        \"    while asks.more() {\",
        \"        let ask = asks.next()\",
        \"        answered(ask.made, ask.refused, made(ask))\",
        \"    }\",
        \"}\",
        \"\",
        \"let codes = env(\\\"\${TOOL_CODES}\\\")\",
        \"if codes == null { asked(env(\\\"\${TOOL_ASKS}\\\")!) } else {\",
        \"    let _ = write_text(codes!, [\${(0..calls.length).map((i) -> \"code_hash(call_\${i}) ?? \\\"\\\"\").join(\", \")}].join(\\\"\\\\n\\\")) catch \\\"\\\"\",
        \"}\",
");
my $r="avra3/src/generators.av";
ed($r, "    AvraToolAnswer,\n", "    AvraToolAnswer,\n    AvraToolCall,\n", "    TOOL_ASKS,\n","    TOOL_ASKS,\n    TOOL_CODES,\n", "    call_shown,\n","    call_shown,\n    calls_program,\n",
"    AvraRunner { run: (asks, known) -> maker.made(asks, known) }","    AvraRunner { run: (asks, known) -> maker.made(asks, known), codes: (calls) -> maker.codes(calls) }",
"        let plans = groups.map((g) -> self.planned(g))
        let ready","        self.built_as(groups.map((g) -> self.planned(g)))
    }

    /// How each build of `plans` ended, in order, as many run at once as the machine's budget lends.
    fn built_as(plans: List<ToolPlan>) -> List<ToolBuild> {
        let ready",
"        let program = tool_program(g.known)
        let manifest = self.manifest(g.asks.map(it.package))
","        self.planned_as(tool_program(g.known), g.asks.map(it.package), named)
    }

    /// The build of the tool `program` is, over generators the packages `generating` declare, named by `named`.
    fn planned_as(program: string, generating: List<string>, named: string) -> ToolPlan {
        let manifest = self.manifest(generating)
",
"    /// What the tool `binary` makes of each ask of `g`,","    /// The code each of `calls` reaches, in order, each package's calls said by a tool of their own: none where that tool
    /// does not stand.
    fn codes(calls: List<AvraToolCall>) -> List<string?> {
        let package = (c: AvraToolCall) -> c.generator.module.package
        let packages = calls.map(package).distinct()
        let held = packages.map((p) -> calls.filter((c) -> package(c) == p))
        let builds = self.built_as(
            [self.planned_as(calls_program(own), [packages[i]], own.map(it.generator.name).distinct().join(\", \@\")) for i, own in held],
        )
        let said = [self.codes_said(build) for build in builds]
        calls
            .map(
                (c) -> {
                    let at = packages.index_of(package(c))
                    said[at].get(held[at].index_of(c))
                },
            )
    }

    /// The code each call of the tool `build` made reaches, as it says them: none where it does not stand or says none.
    fn codes_said(build: ToolBuild) -> List<string> {
        let binary = match build { .Standing(binary) -> binary, .Refused(_) or .Stopped(_) -> { return [] } }
        let dir = \"\${self.root}/.avra-cache/tool/run-\${this_process()}\"
        let _ = make_dirs(dir) catch { return [] }
        let at = \"\${dir}/codes\"
        let ran = cmd(tool_at(\"tool\", binary), []) with { env: untraced().with_var(TOOL_CODES, at), own_group: false }
        let said = if ran.run() is .Ok { read_text(at) catch \"\" } else { \"\" }
        let _ = removed_tree(dir)
        said.split(\"\\n\").filter(!it.is_empty())
    }

    /// What the tool `binary` makes of each ask of `g`,");
ed("std-avra/src/tests/generated_spec.av","            asks.map(answer)
        },
    }","            asks.map(answer)
        },
        codes: (calls) -> calls.map((_c) -> null),
    }");
