undef $/; sub r { my($f)=@_; open F,$f or die $f; my $x=<F>; close F; $x } sub w { my($f,$x)=@_; open F,">$f.new"; print F $x; close F; rename "$f.new",$f }
sub s1 { my($a,$b)=@_; my $c=()=/\Q$a\E/g; die "$c: $a" unless $c==1; s/\Q$a\E/$b/ }
$_=r("std-avra/src/package.av");
s1("            .concat(self.refused_in(self.judged_files()))\n            .filter(!old_test(it.file.file.path()))\n","            .concat(self.refused_in(self.sources()))\n");
s1("    /// Each file of this package a check reads: every one but the old compiler's tests.\n    fn judged_files() -> List<AvraSourceFile> { self.sources().filter(!old_test(it.path())) }\n\n","");
s1("for f in self.listed() if !old_test(f.path()) for i in","for f in self.listed() for i in");
s1("self.judged_files().length","self.sources().length"); s1("self.judged_files()","self.sources()");
s1("self.listed().filter(old_test(it.path())).length","self.listing().left.length");
s1("    verbs: List<string> = [],\n}\n\n/// Where a package's sources","    verbs: List<string> = [],
    left: List<string> = [],
}

impl AvraSources {
    /// The package whose sources `found` stand below `root`, given the verbs `verbs`: the old compiler's tests left out.
    static fn found(root: string, found: List<string>, verbs: List<string> = []) -> AvraSources {
        AvraSources { root: root, paths: found.filter(!old_test(it)), verbs: verbs, left: found.filter(old_test(it)) }
    }
}

/// Where a package's sources");
s1("is given from outside — the prelude's — and the files of verbs it gives the language's own types, each read as the
/// type its path names.","is given from outside — the prelude's — the files of verbs it gives the language's own types, each read as the type its
/// path names, and the files left out of it, tests of the old compiler.");
s1("        AvraSources {
            root: SOURCES,
            paths: listed.concat(self.admitted().filter((p) -> !listed.contains(p))),
            verbs: if self.name == PRELUDE { self.listed_under(VERBS) } else { [] },
        }","        AvraSources.found(
            SOURCES,
            listed.concat(self.admitted().filter((p) -> !listed.contains(p))),
            if self.name == PRELUDE { self.listed_under(VERBS) } else { [] },
        )");
w("std-avra/src/package.av",$_);
$_=r("std-avra/src/tests/package_spec.av");
s1("P.list(AvraSources { root: \"src\", paths: [\"src/a.av\", \"src/a_test.av\"] })","P.list(AvraSources.found(\"src\", [\"src/a.av\", \"src/a_test.av\"]))");
w("std-avra/src/tests/package_spec.av",$_);
$_=r("std-avra/src/tests/packages_spec.av");
s1("use \@std.test.{same}","use \@std.test.{all_of, same}");
s1("    for p, t in {\"src/lib.av\": \"fn own() -> int { 1 }\\n\", \"src/m/k.av\": \"fn kept() -> int { 1 }\\n\", (at): text} {
        ctx.engine.buffered(EnginePlace.Package(\"\@x.lib\").at(p), t)
    }
","    let here = EnginePlace.Package(\"\@x.lib\")
    ctx.engine.buffered(here.at(\"src/lib.av\"), \"fn own() -> int { 1 }\\n\")
    ctx.engine.buffered(here.at(\"src/m/k.av\"), \"fn kept() -> int { 1 }\\n\")
    ctx.engine.buffered(here.at(at), text)
");
w("std-avra/src/tests/packages_spec.av",$_);
