undef $/; sub r { my($f)=@_; open F,$f or die $f; my $x=<F>; close F; $x } sub w { my($f,$x)=@_; open F,">$f.new"; print F $x; close F; rename "$f.new",$f }
sub s1 { my($a,$b)=@_; my $c=()=/\Q$a\E/g; die "$c: $a" unless $c==1; s/\Q$a\E/$b/ }
$_=r("std-avra/src/declarations.av");
s1("    /// it means, since what a generator makes is kept apart from nothing.\n","    /// it means, since what a generator makes is kept apart from nothing — but a private fn's wrapper, kept apart as that fn is.\n");
s1("            !(self.face(e).exported && self.face(s).exported)\n    }\n","            !(self.face(e).exported && self.face(s).exported) &&
            !self.wraps_private(e)
    }

    /// Whether the made declaration at `e` wraps a private fn of the file it is made for, whose body stands moved aside.
    fn wraps_private(e: AvraSite) -> bool {
        let origin = self.files[e.file].origin()
        !self.face(e).exported &&
            [s for f, s in self.surfaces if self.files[f] == origin].any((s) -> s.faces.any(it.declared.name == moved_aside(e.name)))
    }\n");
s1("AvraVoice, read_file}","AvraVoice, moved_aside, read_file}");
w("std-avra/src/declarations.av",$_);
$_=r("std-avra/src/names.av");
s1("    unresolved_among(found ?? t.resolved(AVRA_SCOPING), answered(t, outside))
        .map((n) -> located(t, n))
","    let worded = words_marked(t)
    unresolved_among(found ?? t.resolved(AVRA_SCOPING), answered(t, outside))
        .filter(!worded(it))
        .map((n) -> located(t, n))
");
s1("/// Whether a name comes from outside the tree `t`'s scopes:","/// Whether a name read in `t` is a word a member's mark says — `\@word(xs) Xs`, the whole of an argument — which the
/// generator that reads the mark is handed as written, and nothing need declare.
fn words_marked(t: SyntaxTree) -> fn(SyntaxNamed) -> bool {
    let arguments = t.enclosing(rules_named([\"argument\"]))
    let marks = t.enclosing(rules_named([\"annotation\", \"call\"]))
    let marked = t.enclosing(rules_named([\"decl\", \"stmt\"]))
    let annotation = AVRA.names.index_of(\"annotation\")
    let declared = AVRA.names.index_of(\"decl\")
    (n) -> {
        let a = arguments[n.at]
        let m = marks[n.at]
        a >= 0 &&
            m >= 0 &&
            t.rule_of(m) == annotation &&
            AvraArgument { tree: t, at: a }.written() == n.name &&
            marked[m] >= 0 &&
            t.rule_of(marked[m]) == declared
    }
}

/// Each rule of the language flagged where it is one of `names`.
fn rules_named(names: List<string>) -> List<bool> { AVRA.names.map(names.contains(it)) }

/// Whether a name comes from outside the tree `t`'s scopes:");
w("std-avra/src/names.av",$_);
