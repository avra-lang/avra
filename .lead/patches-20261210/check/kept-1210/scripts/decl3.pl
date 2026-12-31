undef $/; sub r { my($f)=@_; open F,$f or die $f; my $x=<F>; close F; $x } sub w { my($f,$x)=@_; open F,">$f.new"; print F $x; close F; rename "$f.new",$f }
sub s1 { my($a,$b)=@_; my $c=()=/\Q$a\E/g; die "$c: $a" unless $c==1; s/\Q$a\E/$b/ }
$_=r("std-avra/src/package.av");
s1("            self.standing(file),\n","");
s1("use names.{AVRA_SCOPING, OWNED, names_in}","use names.{AVRA_SCOPING, AvraAloft, OWNED, names_in}");
s1("    fn aloft(file: AvraSourceFile) -> List<string> {","    fn aloft(file: AvraSourceFile) -> Map<string, AvraAloft> {");
s1("        let bound = parts.flat_map(it.bound).concat(self.standing(file).keys())\n","        let bound = parts.flat_map(it.bound)\n        let standing = self.standing(file)\n");
s1("        parts
            .flat_map(it.under)
            .filter((n) -> bound.contains(n) && !own.contains(n) && !OWNED.contains(n))
            .distinct()
","        mut out: Map<string, AvraAloft> = {}
        for n in parts.flat_map(it.under) {
            if own.contains(n) || OWNED.contains(n) { continue }
            let of = standing.get(n)
            when {
                of != null -> { out.set(n, AvraAloft.Instance(of!)) }
                bound.contains(n) -> { out.set(n, AvraAloft.Bound) }
                _ -> {}
            }
        }
        out
");
w("std-avra/src/package.av",$_);
$_=r("std-avra/src/lowers.av");
s1("    aloft: List<string>,\n","    aloft: Map<string, AvraAloft>,\n"); s1("    aloft: List<string> = [],","    aloft: Map<string, AvraAloft> = {},");
s1("use names.{AVRA_SCOPING, names_said","use names.{AVRA_SCOPING, AvraAloft, names_said");
w("std-avra/src/lowers.av",$_);
$_=r("std-avra/src/names.av");
s1("aloft: List<string>)","aloft: Map<string, AvraAloft>)");
s1("        (n) -> if aloft.contains(n.name) { floored(n) } else { undefined(n) },","        (n) -> match aloft.get(n.name) {
            null -> undefined(n),
            .Bound -> floored(n),
            .Instance(of) -> instance_aloft(n, of),
        },");
s1("/// Every name law of the tree `t`:","/// What a name at a file's top is that no fn body sees: a run-time binding, or an instance of the component named that
/// declares nothing.
\@Encoded
export enum AvraAloft {
    Bound
    Instance(of: string)
}

/// Every name law of the tree `t`:");
s1("/// The remedy for a name nothing answers:","/// A fn body reads no instance that is a statement of its file's run.
export fn instance_aloft(n: AvraNamed, of: string) -> AvraVoice {
    AvraVoice {
        said: \"a fn cannot read `\${n.name}`: it is a statement, an instance of `\${of}`, which declares nothing, and a fn body sees declarations alone\",
        help: \"write `export \${of} \${n.name} { … }` to declare it, or pass `\${n.name}` in as a parameter\",
    }
}

/// The remedy for a name nothing answers:");
w("std-avra/src/names.av",$_);
$_=r("std-avra/src/tests/generated_spec.av");
s1("    then \"an instance of a component with no `declares` asks nothing\" {","    then \"a private instance is a declaration too: a fn of its file reads it and what it makes, and no other file may\" {
        ctx engine = Engine.opened(memory_store(), definitions())
        ctx generating = per_ask(maker_made)
        listed(
            \"use t.{g}\\n\\nlet v = g()\\n\",
            gen: MAKER,
            t: \"use \@q.gen.{maker}\\n\\nmaker M { word: \\\"m\\\" }\\n\\nexport fn g() -> string { M.word + V { at: M.word }.at }\\n\\nexport type T = { k: int }\\n\\nimpl T {\\n    fn n() -> int { 1 }\\n}\\n\",
        )
        let own = APP.checked().map(it.voice.said).join(\" / \")
        ctx.engine.buffered(EnginePlace.Package(\"app\").at(\"src/other.av\"), \"use t.{V}\\n\\nfn f(v: V) -> string { v.at }\\n\")
        same(\"\${own} | \${APP.checked().map(it.voice.said).join(\" / \")}\", \" | `t` keeps `V` private\")
    }
    then \"two files' private instances of one name, and what each makes, are each file's own\" {
        ctx engine = Engine.opened(memory_store(), definitions())
        ctx generating = per_ask(maker_made)
        listed(
            \"let v = 1\\n\",
            gen: MAKER,
            t: \"use \@q.gen.{maker}\\n\\nmaker M { word: \\\"m\\\" }\\n\\nexport fn g() -> string { V { at: M.word }.at }\\n\",
        )
        ctx.engine
            .buffered(
                EnginePlace.Package(\"app\").at(\"src/other.av\"),
                \"use \@q.gen.{maker}\\n\\nmaker M { word: \\\"n\\\" }\\n\\nexport fn h() -> string { V { at: M.word }.at }\\n\",
            )
        ctx.engine.buffered(EnginePlace.Package(\"app\").at(\"src/main.av\"), \"use t.{g}\\nuse other.{h}\\n\\nlet v = g() + h()\\n\")
        let checked = APP.checked().map(it.voice.said).join(\" / \")
        same(\"\${checked} | \${APP.program(\"src/main.av\").refused.map(it.voice.said).join(\" / \")}\", \" | \")
    }
    then \"a private instance that declares nothing is a statement, and a fn reading it is told so\" {
        ctx engine = Engine.opened(memory_store(), definitions())
        ctx generating = per_ask(maker_made)
        listed(
            \"let v = 1\\n\",
            gen: \"export component plain {\\n    word: string = \\\"\\\"\\n}\\n\",
            t: \"use \@q.gen.{plain}\\n\\nplain M { word: \\\"m\\\" }\\n\\nfn g() -> string { M.word }\\n\\nexport type T = { k: int }\\n\\nimpl T {\\n    fn n() -> int { 1 }\\n}\\n\",
        )
        same(
            APP.checked().map(it.voice.said).join(\" / \"),
            \"a fn cannot read `M`: it is a statement, an instance of `plain`, which declares nothing, and a fn body sees declarations alone\",
        )
    }
    then \"an instance of a component with no `declares` asks nothing\" {");
s1("/// What the stub runner makes of any annotated item:","/// A component whose instances make declarations.
const MAKER: string = \"use \@std.meta.{Directive, Named}\\n\\nexport component maker {\\n    word: string = \\\"\\\"\\n    fn declares(site: Named) -> List<Directive> { [] }\\n}\\n\"

/// What the stub runner makes of an instance of it: one type, and nothing of any other item.
fn maker_made(a: AvraGeneratorAsk) -> AvraGenerated {
    if a.call == AvraGeneratorCall.Member(\"declares\") { AvraGenerated.Made([\"export type V = { at: string }\\n\"]) } else { AvraGenerated.Made([]) }
}

/// What the stub runner makes of any annotated item:");
w("std-avra/src/tests/generated_spec.av",$_);
