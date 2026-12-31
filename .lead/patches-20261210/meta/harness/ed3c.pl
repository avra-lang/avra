use strict;
sub ed { my ($f,@p)=@_; open my $h,'<',$f or die $f; local $/; my $t=<$h>; close $h;
  while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; $n==1 or die "$f: $n of <<$a>>\n"; my $i=index($t,$a); substr($t,$i,length $a)=$b; }
  open $h,'>',$f; print $h $t; close $h }
ed('std-build/src/test.av',"use \@std.avrac.core.{symbols_of}","use \@std.avrac.core.{some_list, symbols_of}");
ed('std-build/src/plan.av',"    if runtime.units().is_empty() { fail BuildRefusal.Plan(runtime_nowhere()) }\n","    if runtime.units().is_empty() { fail BuildRefusal.Plan(runtime_nowhere()) }\n    let _ = c_stood(runtime.library(CLinkage.Linked))?\n");
ed('std-build/src/tests/build_spec.av',
"use \@std.engine.store.{memory_store}", "use \@std.engine.store.{EnginePath, disk_store, memory_store}",
"match placed_at(hash(\"pear\".bytes()), \"group 0's object\") {", "match placed_at(() -> .Ok(hash(\"pear\".bytes())), \"group 0's object\") {",
"                .Err(r) -> r == BuildRefusal.Unheld(\"group 0's object\"),\n            }\n        }\n    }\n", <<'B',
                .Err(r) -> r == BuildRefusal.Unheld("group 0's object"),
            }
        }
    }
    given "a store whose file of a blob is gone" {
        let at = joined_path(temp_dir(), "avra_build_lost.${this_process()}")
        let _ = make_dirs(at)
        defer { let _ = removed_tree(at) }
        ctx engine = Engine.opened(disk_store(EnginePath(at)), build_definitions())
        let wide = "pear ".repeat(40000).bytes()
        then "placing it asks for it again, once, and places what is made" {
            let asks = Cell.new(0)
            let made = () -> {
                asks.set(asks.get() + 1)
                let h: Result<EngineHash, BuildRefusal> = if asks.get() == 1 { .Ok(hash(wide)) } else { .Ok(ctx.engine.kept(wide)) }
                h
            }
            let _ = ctx.engine.kept(wide)
            let _ = removed_tree("${at}/blobs/${hash(wide).spelled()}")
            match placed_at(made, "group 0's object") {
                .Ok(path) -> facts({ "asked twice": asks.get() == 2, "it stands": exists(path) }),
                .Err(_) -> facts({ "placed": false }),
            }
        }
    }
B
"use \@std.engine.hash.{hash}", "use \@std.engine.hash.{EngineHash, hash}\nuse \@std.io.{exists, make_dirs, removed_tree, temp_dir, this_process}\nuse \@std.path.{joined_path}",
);
ed('std-c/src/tests/object_spec.av',"b.made.first()?.path ?? \"\"","b.made.first() ?? \"\"");
ed('std-c/src/tests/clang_spec.av',"let path = p.built().made.first()?.path ?? \"\"","let path = p.built().made.first() ?? \"\"",
"{ bitcode: true }).made.first()?.path ?? \"\"","{ bitcode: true }).made.first() ?? \"\"");
ed('std-c/src/tests/support/place.av',
"/// What one process made of the package: its objects, its refusals, and how many files clang compiled.\nexport type Built = { made: List<CObject>,", "/// What one process made of the package: where its objects stand, its refusals, and how many files clang compiled.\nexport type Built = { made: List<string>,",
"        self.counted(self.package(way).objects(), before)", "        self.counted(self.package(way).object_files(), before)",
"        self.counted(self.package(self.way()).objects(), before)", "        self.counted(self.package(self.way()).object_files(), before)",
"self.package(self.way()).unit(path).object()]", "self.package(self.way()).unit(path).object_file()]",
"fn counted(objects: List<Result<CObject, CRefusal>>,", "fn counted(objects: List<Result<string, CRefusal>>,",
"b.made.map(text_at(it.path) ??", "b.made.map(text_at(it) ??",
"b.made.map(it.path).concat", "b.made.concat",
"/// The object a compile made, as a list of none or one.\nfn made_of(r: Result<CObject, CRefusal>) -> List<CObject>", "/// Where the object a compile made stands, as a list of none or one.\nfn made_of(r: Result<string, CRefusal>) -> List<string>",
"fn refused_of(r: Result<CObject, CRefusal>)", "fn refused_of(r: Result<string, CRefusal>)",
);
ed('std-c/src/tests/library_spec.av',
"use library.{CLinkage, library_of}", "use library.{CLinkage}",
"    match p.package(p.way()).library(linkage) { .Ok(l) -> l.path, .Err(_) -> \"\" }", "    p.package(p.way()).library_file(linkage) catch \"\"",
<<'A', <<'B',
            let asked = () -> match p.package(p.way()).library(CLinkage.Linked) {
                .Ok(l) -> l.path,
                .Err(e) -> e.describe().message,
            }
A
            let asked = () -> p.package(p.way()).library_file(CLinkage.Linked) catch e -> e.describe().message
B
"its blob lost, it is made again of objects whose files went too", "its blob lost, and every object's, it is made again of units compiled again",
"wide(\"a_half\", 40000)", "wide(\"a_half\", 100000)", "wide(\"b_half\", 40000)", "wide(\"b_half\", 100000)",
<<'A', <<'B',
            let objects = p.package(p.way()).made()
            let asked = () -> match library_of(objects, CLinkage.Linked, p.way()) {
                .Ok(l) -> l.path,
                .Err(e) -> e.describe().message,
            }
A
            let units = p.package(p.way()).units()
            let asked = () -> library_file_of(units, CLinkage.Linked, p.way()) catch e -> e.describe().message
B
"        then \"of C that does not compile, there is none\" {", <<'B',
        then "its objects' blobs lost before it is first asked, it is made of objects compiled again" {
            let p = two("lost_before")
            p.c("src/c/wide.c", wide("wide", 100000))
            ctx engine = p.engine()
            let object = p.package(p.way()).unit("src/c/wide.c").object_file() catch ""
            files_gone(object)
            exists(p.package(p.way()).library_file(CLinkage.Linked) catch "") && object != ""
        }
        then "of C that does not compile, there is none" {
B
"    given \"the names a package defines\" {\n", <<'B',
    given "the names a package defines" {
        then "are read of an object compiled again where its blob was lost" {
            let p = real("names_lost")
            p.c("src/c/wide.c", wide("wide", 100000))
            ctx engine = p.engine()
            let object = p.package(p.way()).unit("src/c/wide.c").object_file() catch ""
            files_gone(object)
            p.package(p.way()).defines() == ["wide"] && object != ""
        }
B
"use library.{CLinkage}\n", "use library.{CLinkage, library_file_of}\n",
"use \@std.io.{text_at}", "use \@std.io.{exists, text_at}",
);
