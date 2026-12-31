undef $/; sub r { my($f)=@_; open F,$f or die $f; my $x=<F>; close F; $x } sub w { my($f,$x)=@_; open F,">$f.new"; print F $x; close F; rename "$f.new",$f }
sub s1 { my($a,$b)=@_; my $c=()=/\Q$a\E/g; die "$c: $a" unless $c==1; s/\Q$a\E/$b/ }
$_=r("std-avra/src/tests/names_spec.av");
s1("    then \"a field, a method, a named argument,","    then \"a word a member's mark says is no reference; a word inside a call there, or marking the item itself, is one\" {
        same(
            missing(
                \"\@derive(gone)\\nenum E {\\n    \@word(xs) A\\n    \@word(made(far)) B\\n}\\n\\ntype T = {\\n    \@word(ys) n: int\\n}\\n\",
            ),
            \"gone\@8 made\@54 far\@59\",
        )
    }
    then \"a field, a method, a named argument,");
w("std-avra/src/tests/names_spec.av",$_);
$_=r("std-avra/src/tests/generated_spec.av");
s1("    then \"a fn of the written name the companion does not mark `\@wraps` moves nothing aside\" {","    then \"a private fn wrapped stands beside a sibling's private fn of its name, and refuses neither\" {
        ctx engine = Engine.opened(memory_store(), definitions())
        ctx generating = per_ask(
            (_a) -> AvraGenerated.Made([\"\@wraps\\nfn f() -> int { f\\\$body() + 1 }\\n\"]),
        )
        listed(
            \"use t.{g}\\n\\nfn f(s: string) -> string { s }\\n\\nlet v = g()\\n\",
            t: \"use \@q.gen.{gen}\\n\\n\@gen\\nfn f() -> int { 1 }\\n\\nexport fn g() -> int { f() }\\n\",
        )
        same(APP.checked().map(it.voice.said).join(\" / \"), \"`t` declares no `T`\")
    }
    then \"a fn of the written name the companion does not mark `\@wraps` moves nothing aside\" {");
w("std-avra/src/tests/generated_spec.av",$_);
$_=r("std-avra/src/tests/packages_spec.av");
s1("/// `\@x.a` and `\@x.b` each reading","/// What `\@x.lib` refuses, its files `lib.av` and `at` reading its own modules by the package's name.
fn refused_within(at: string, text: string) -> string {
    ctx engine = Engine.opened(memory_store(), definitions())
    let lib = AvraPackage { name: \"\@x.lib\" }
    for p, t in {\"src/lib.av\": \"fn own() -> int { 1 }\\n\", \"src/m/k.av\": \"fn kept() -> int { 1 }\\n\", (at): text} {
        ctx.engine.buffered(EnginePlace.Package(\"\@x.lib\").at(p), t)
    }
    lib.list(AvraSources { root: \"src\", paths: [\"src/lib.av\", \"src/m/k.av\", at] })
    lib.checked().map(it.voice.said).join(\" / \")
}

/// `\@x.a` and `\@x.b` each reading");
s1("    then \"a tool reads its site's package as the site does,","    then \"a package's tests read its private names by its own name, as they do by the module alone; no other file does\" {
        all_of(
            [
                same(refused_within(\"src/tests/t.av\", \"use \@x.lib.{own}\\n\\nfn f() -> int { own() }\\n\"), \"\"),
                same(refused_within(\"src/tests/t.av\", \"use \@x.lib.lib.{own}\\n\\nfn f() -> int { own() }\\n\"), \"\"),
                same(refused_within(\"src/m/tests/t.av\", \"use \@x.lib.m.{kept}\\n\\nfn f() -> int { kept() }\\n\"), \"\"),
                same(
                    refused_within(\"src/o.av\", \"use \@x.lib.m.{kept}\\n\\nfn f() -> int { kept() }\\n\"),
                    \"`\@x.lib.m` keeps `kept` private\",
                ),
            ],
        )
    }
    then \"a tool reads its site's package as the site does,");
w("std-avra/src/tests/packages_spec.av",$_);
$_=r("std-avra/src/tests/package_spec.av");
s1("spec \"package — attacked\" {","spec \"package — the old compiler's tests\" {
    then \"are left out and counted: no file judged, nothing said of them\" {
        ctx engine = Engine.opened(memory_store(), definitions())
        ctx.engine.buffered(file(\"src/a.av\"), \"export fn f() -> int { 1 }\")
        ctx.engine.buffered(file(\"src/a_test.av\"), \"nowhere { gone() }\\nfn (\")
        P.list(AvraSources { root: \"src\", paths: [\"src/a.av\", \"src/a_test.av\"] })
        let v = P.verdict()
        same(\"\${v.said.length} refused, \${v.files} files, \${v.unbroken} unbroken, \${v.left} left out\", \"0 refused, 1 files, 1 unbroken, 1 left out\")
    }
}

spec \"package — attacked\" {");
w("std-avra/src/tests/package_spec.av",$_);
