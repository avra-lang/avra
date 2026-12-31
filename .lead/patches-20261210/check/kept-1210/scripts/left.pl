undef $/; sub r { my($f)=@_; open F,$f or die $f; my $x=<F>; close F; $x } sub w { my($f,$x)=@_; open F,">$f.new"; print F $x; close F; rename "$f.new",$f }
sub s1 { my($a,$b)=@_; my $c=()=/\Q$a\E/g; die "$c: $a" unless $c==1; s/\Q$a\E/$b/ }
$_=r("std-engine/src/verify.av");
s1("        self.let_go(gone.keys())\n","        if traced() { eprintln(\"Q let go \${gone.length} of \${self.every_held().length} for \${keys.length}\") }\n        self.let_go(gone.keys())\n");
w("std-engine/src/verify.av",$_);
$_=r("std-engine/src/engine.av");
s1("        self.told(EngineEvent.Found(q))\n        if","        self.told(EngineEvent.Found(q))\n        if traced() { eprintln(\"Q found \${q.query}\") }\n        if");
w("std-engine/src/engine.av",$_);
$_=r("std-avra/src/imports.av");
s1("        let home = self.homes[f].last()!\n        let tested = home == \"\${module}.tests\" ||\n            home == TESTS && !members.is_empty() && !self.nested[members[0]]\n        import_judged(f, at, AvraReader.Own(tested), i, members.map((m) -> self.d.surfaces[m]))",
"        let nested = members.is_empty() || self.nested[members[0]]\n        import_judged(f, at, own_reader(self.homes[f].last()!, module, nested), i, members.map((m) -> self.d.surfaces[m]))");
s1("/// Who reads a module's names:","/// Who a file whose home is the module `home` is to the module `module` of its own package, `nested` where that stands in a\n/// directory of its own: one of its own tests, or not.\nexport fn own_reader(home: string, module: string, nested: bool) -> AvraReader { AvraReader.Own(home == \"\${module}.tests\" || home == TESTS && !nested) }\n\n/// Who reads a module's names:");
s1("export fn in_tests(path: string) -> bool { path.split(\"/\").contains(TESTS) }\n","export fn in_tests(path: string) -> bool { path.split(\"/\").contains(TESTS) }\n\n/// Whether the file at `path` is a test of the old compiler, whose words are no block this one reads.\nexport fn old_test(path: string) -> bool { path.ends_with(\"_test.av\") }\n");
w("std-avra/src/imports.av",$_);
$_=r("std-avra/src/package.av");
s1("if i != null for r in AvraPackage { name: i!.package! }.offering(f, at, i!)]","if i != null for r in AvraPackage { name: i!.package! }.offering(f, at, i!, self.reader_of(p, i!))]\n    }\n\n    /// Who the file `file` of this package is to the module the import `i` names: a `use` may spell its own package's name.\n    fn reader_of(file: AvraSourceFile, i: AvraImport) -> AvraReader {\n        if i.package != self.name { return AvraReader.Foreign }\n        let root = self.listing().root\n        let nested = self.files_of(i.path).first()?.path().strip_prefix(\"\${root}/\")?.contains(\"/\") ?? true\n        own_reader(modules_of(file.path(), root).last()!, i.path.join(\".\"), nested)");
s1("fn offering(f: int, at: int, i: AvraImport) -> List<AvraRefusal> {","fn offering(f: int, at: int, i: AvraImport, reader: AvraReader) -> List<AvraRefusal> {");
my $n=0; s/(fn offering.*?\n    \}\n)/my $x=$1; $n=($x=~s{AvraReader\.Foreign}{reader}g); $x/se; die "n$n" unless $n==2;
s1("            .concat(self.refused_in(self.sources()))\n","            .concat(self.refused_in(self.judged_files()))\n            .filter(!old_test(it.file.file.path()))\n");
s1("    /// This package judged, as one kept answer:","    /// Each file of this package a check reads: every one but the old compiler's tests.\n    fn judged_files() -> List<AvraSourceFile> { self.sources().filter(!old_test(it.path())) }\n\n    /// This package judged, as one kept answer:");
s1("for f in self.listed() for i in self.idioms(f) if !i.licensed],\n            files: self.sources().length,","for f in self.listed() if !old_test(f.path()) for i in self.idioms(f) if !i.licensed],\n            files: self.judged_files().length,\n            left: self.listed().filter(old_test(it.path())).length,");
s1("self.sources().filter((p) -> self.unread(p).is_empty()).length","self.judged_files().filter((p) -> self.unread(p).is_empty()).length");
s1("/// A package judged: each refusal of it, each idiom its written files hold that no licence does, and how many files it\n/// is, how many of them read unbroken.","/// A package judged: each refusal of it, each idiom its written files hold that no licence does, how many files it is, how\n/// many of them read unbroken, and how many were left unread, tests of the old compiler.");
s1("files: int, unbroken: int }","files: int, unbroken: int, left: int }");
w("std-avra/src/package.av",$_);
$_=r("avra3/src/check.av");
s1("        if v.said.is_empty() && held == 0","        if v.left > 0 { eprintln(left_out(v.left)) }\n        if v.said.is_empty() && held == 0");
s1("fn unnamed_baseline()","fn left_out(files: int) -> string { \"\${files} files left out: tests of the old compiler\" }\n\nfn unnamed_baseline()");
w("avra3/src/check.av",$_);
