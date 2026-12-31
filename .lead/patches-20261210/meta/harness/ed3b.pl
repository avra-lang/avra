use strict;
sub ed { my ($f,@p)=@_; open my $h,'<',$f or die $f; local $/; my $t=<$h>; close $h;
  while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; $n==1 or die "$f: $n of <<$a>>\n"; my $i=index($t,$a); substr($t,$i,length $a)=$b; }
  open $h,'>',$f; print $h $t; close $h }
ed('std-avrac/src/compiler/item_c.av',
"use \@std.c.{BuildTarget, CDecl, CLibrary, CLinkage,", "use \@std.c.{BuildTarget, CDecl, CLinkage,",
"    .Ok(library_path(c_library(engine, c_package(engine, package), CLinkage.Opened(words)))?)\n", "    .Ok(c_library_file(engine, c_package(engine, package), CLinkage.Opened(words))?)\n",
"    library_path(c_library(engine, runtime_c(engine, instruments), CLinkage.Linked))\n", "    c_library_file(engine, runtime_c(engine, instruments), CLinkage.Linked)\n",
"    library_path(c_library(engine, c_package(engine, package), CLinkage.Linked))\n", "    c_library_file(engine, c_package(engine, package), CLinkage.Linked)\n",
"/// Where a library stands, or what was refused of it.\nfn library_path(made: Result<CLibrary, CRefusal>) -> Result<string, CRefusal> { .Ok((made?).path) }\n\n", "",
"    match c_unit_object(engine, leaves, HOT_LEAVES_FILE) {\n        .Ok(o) -> .Ok(o.path),", "    match c_unit_file(engine, leaves, HOT_LEAVES_FILE) {\n        .Ok(path) -> .Ok(path),",
"/// Where an object a compile made stands; absent where it was refused.\nexport fn made_path(r: Result<CObject, CRefusal>) -> string? { match r { .Ok(o) -> o.path, .Err(_) -> null } }\n\n", "",
<<'A', <<'B',
/// The object of `c`'s file `path`, asked alone.
@input("link")
export fn c_unit_object(program: QueryEngine, c: CPackage, path: string) -> Result<
    CObject,
    CRefusal,
> {
    c_asking(program, c).answering(() -> c.unit(path).object())
}

/// The library of `c` a link names or a run opens.
@input("link")
export fn c_library(program: QueryEngine, c: CPackage, linkage: CLinkage) -> Result<
    CLibrary,
    CRefusal,
> {
    c_asking(program, c).answering(() -> c.library(linkage))
}
A
/// Where each of `c`'s objects stands, the ones that were made.
@input("link")
export fn c_object_files(program: QueryEngine, c: CPackage) -> List<string> {
    c_asking(program, c).answering(() -> c.object_files().filter_map(it catch null))
}

/// Where the object of `c`'s file `path` stands, asked alone.
@input("link")
export fn c_unit_file(program: QueryEngine, c: CPackage, path: string) -> Result<string, CRefusal> {
    c_asking(program, c).answering(() -> c.unit(path).object_file())
}

/// Where the library of `c` a link names or a run opens stands.
@input("link")
export fn c_library_file(program: QueryEngine, c: CPackage, linkage: CLinkage) -> Result<string, CRefusal> {
    c_asking(program, c).answering(() -> c.library_file(linkage))
}
B
);
ed('std-avrac/src/compiler/item_links.av',
"{ c_objects(engine, c_package(engine, package)).filter_map(made_path) }", "{ c_object_files(engine, c_package(engine, package)) }",
);
ed('avra3/src/image.av',
"    match runtime_c().library(CLinkage.Linked) {\n        .Ok(lib) -> .Ok(lib.path),", "    match runtime_c().library_file(CLinkage.Linked) {\n        .Ok(file) -> .Ok(file),",
"    match c.library(CLinkage.Linked) {\n        .Ok(lib) -> .Ok([lib.path]),", "    match c.library_file(CLinkage.Linked) {\n        .Ok(file) -> .Ok([file]),",
"    match c.unit(HOT_LEAVES_FILE).object() {\n        .Ok(o) -> .Ok(o.path),", "    match c.unit(HOT_LEAVES_FILE).object_file() {\n        .Ok(file) -> .Ok(file),",
);
ed('std-build/src/front.av',
"/// What a program links beside its objects: the linker, the words before the objects, the words after, the runtime; and\n/// the archives of its packages' C, which a link in memory searches (the words name the C for the system linker).\n\@Encoded\nexport type BuildLinkPlan = { linker: string, head: List<string>, words: List<string>, runtime: string, c_archives: List<string> }",
"/// What a program links beside its objects: the linker, the words before the objects, what each package links, the words\n/// after those, and the runtime's C. It names C by its package and never by a file, which a link asks for as it runs.\n\@Encoded\nexport type BuildLinkPlan = { linker: string, head: List<string>, packages: List<BuildPackageLinked>, words: List<string>, runtime: CPackage }\n\n/// What a package links: its words, its C, and the archive of it; none where it has no C.\n\@Encoded\nexport type BuildPackageLinked = { words: List<string>, c: CPackage, archive: CLibrary? }",
"use \@std.engine.encoding", "use \@std.c.{CLibrary, CPackage}\nuse \@std.engine.encoding",
);
ed('std-build/src/plan.av',
"use \@std.c.{BuildTarget, CLinkage, CPackage, CRefusal, CWay}", "use \@std.c.{BuildTarget, CLibrary, CLinkage, CPackage, CRefusal, CWay}",
"    let made = [c_made(p, links[i].way) for i, p in l.packages]\n", "",
<<'A', <<'B',
            words: [w for i, k in links for w in k.words.concat(made[i])]
                .concat(stack_words(profile))
                .concat(pool_words(instruments)),
            runtime: archived(runtime)?,
            c_archives: [archived(CPackage { name: p, way: links[i].way })? for i, p in l.packages if has_c(p, links[i].way)],
        },
    )
}
A
            packages: [package_linked(links[i], CPackage { name: p, way: links[i].way })? for i, p in l.packages],
            words: stack_words(profile).concat(pool_words(instruments)),
            runtime: runtime,
        },
    )
}

/// What a package links: the words of `link`, and its C `c`.
fn package_linked(link: BuildPackageLink, c: CPackage) -> Result<BuildPackageLinked, BuildRefusal> {
    let archive: CLibrary? = if c.units().is_empty() { null } else { c_stood(c.library(CLinkage.Linked))? }
    .Ok(BuildPackageLinked { words: link.words, c: c, archive: archive })
}

impl BuildLinkPlan {
    /// The words after the program's objects: each package's and its C's objects, then the plan's own, the runtime last.
    fn words_after() -> Result<List<string>, BuildRefusal> {
        let packages = [w for p in self.packages for w in p.words.concat([c_stood(f)? for f in p.c.object_files()])]
        .Ok(packages.concat(self.words).concat([archive_file(self.runtime)?]))
    }

    /// The archives a run in memory searches: its packages' C, then the runtime.
    fn archives() -> Result<List<string>, BuildRefusal> {
        .Ok([archive_file(c)? for c in [p.c for p in self.packages if p.archive != null].concat([self.runtime])])
    }
}
B
<<'A', <<'B',
/// Whether the package `p` has C of its own: a file of it, compiled or refused.
fn has_c(p: string, way: CWay) -> bool { !CPackage { name: p, way: way }.units().is_empty() }

/// The objects of the package `p`'s own C, compiled `way`.
fn c_made(p: string, way: CWay) -> List<string> { CPackage { name: p, way: way }.made().map(it.path) }

/// The archive of `c`; what was refused, said, and asked again the next run.
fn archived(c: CPackage) -> Result<string, BuildRefusal> {
    match c.library(CLinkage.Linked) {
        .Ok(lib) -> .Ok(lib.path),
        .Err(e) -> .Err(this_run_only(c_said(e))),
    }
}
A
/// Where the archive of `c` stands.
fn archive_file(c: CPackage) -> Result<string, BuildRefusal> { c_stood(c.library_file(CLinkage.Linked)) }

/// What C answered; what was refused, said, and asked again the next run.
fn c_stood<T>(made: Result<T, CRefusal>) -> Result<T, BuildRefusal> {
    match made {
        .Ok(t) -> .Ok(t),
        .Err(e) -> .Err(this_run_only(c_said(e))),
    }
}
B
);
ed('std-build/src/link.av',
"use \@std.engine.engine.{EngineDefinition, engine}", "use \@std.engine.engine.{EngineDefinition, asked_while_lost, engine}",
"[placed_at(self.object(BuildGroup(g))?, \"group \${g}'s object\")? for g in 0..self.group_total()]", "[placed_at(() -> self.object(BuildGroup(g)), \"group \${g}'s object\")? for g in 0..self.group_total()]",
<<'A', <<'B',
    fn archives() -> List<string> {
        let plan = entry_planned(self)
        plan.c_archives.concat([plan.runtime])
    }
A
    fn archives() -> List<string> { answered(() -> entry_planned(self).archives()) }
B
"            .concat(plan.words)\n            .concat([plan.runtime, \"-lm\", \"-o\", out])", "            .concat(plan.words_after()?)\n            .concat([\"-lm\", \"-o\", out])",
<<'A', <<'B',
/// Where the blob `h` stands as a file; why it stands in none, naming `what` it is.
fn placed_at(h: EngineHash, what: string) -> Result<string, BuildRefusal> {
    match ctx.engine.placed(h) {
        .At(at) -> .Ok(at.of),
        .Unheld -> .Err(this_run_only(BuildRefusal.Unheld(what))),
        .Unwritten -> .Err(this_run_only(BuildRefusal.Unplaced(what))),
        .Unleased(why) -> .Err(this_run_only(BuildRefusal.Unleased(what, why))),
    }
}
A
/// Where the blob `named` answers stands as a file, made again where the store had lost it; why it stands in none, naming
/// `what` it is.
fn placed_at(named: fn() -> Result<EngineHash, BuildRefusal>, what: string) -> Result<string, BuildRefusal> {
    match asked_while_lost(() -> placed(named()?, what), it is .Unheld) {
        .Ok(path) -> .Ok(path),
        .Err(why) -> .Err(this_run_only(why)),
    }
}

/// Where the store stands the blob `h`, which is `what`.
fn placed(h: EngineHash, what: string) -> Result<string, BuildRefusal> {
    match ctx.engine.placed(h) {
        .At(at) -> .Ok(at.of),
        .Unheld -> .Err(BuildRefusal.Unheld(what)),
        .Unwritten -> .Err(BuildRefusal.Unplaced(what)),
        .Unleased(why) -> .Err(BuildRefusal.Unleased(what, why)),
    }
}
B
);
ed('std-build/src/object.av',
<<'A', <<'B',
fn entry_planned(b: Build) -> BuildLinkPlan {
    match link_plan(b.entries[0], b.target, b.profile) {
        .Ok(p) -> p,
        .Err(r) -> {
            avra_trap(r.words())
            entry_planned(b)
        },
    }
}
A
fn entry_planned(b: Build) -> BuildLinkPlan { answered(() -> link_plan(b.entries[0], b.target, b.profile)) }

/// What `asked` answers; the build stops, in the refusal's words, where it is refused.
fn answered<T>(asked: fn() -> Result<T, BuildRefusal>) -> T {
    match asked() {
        .Ok(t) -> t,
        .Err(r) -> {
            avra_trap(r.words())
            answered(asked)
        },
    }
}
B
);
ed('std-build/src/test.av',
"        let c = entry_planned(self.build).c_archives\n", "        let c = [a.digest() for p in entry_planned(self.build).packages for a in some_list(p.archive)]\n",
);
