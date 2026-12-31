use strict;
sub ed { my ($f,@p)=@_; open my $h,'<',$f or die $f; local $/; my $t=<$h>; close $h;
  while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; $n==1 or die "$f: $n of <<$a>>\n"; my $i=index($t,$a); substr($t,$i,length $a)=$b; }
  open $h,'>',$f; print $h $t; close $h }
# engine
ed('std-engine/src/engine.av', "/// The engines in this process that read through another or are read through, by id", <<'A' . "/// The engines in this process that read through another or are read through, by id");
/// What `asked` answers, asked again once where its refusal is one `lost` takes: the store had lost a blob an answer
/// names, and missing it let that answer go, so asked again it is made again.
export fn asked_while_lost<T, E>(asked: fn() -> Result<T, E>, lost: fn(E) -> bool) -> Result<T, E> {
    let first = asked()
    match first {
        .Err(why) -> if lost(why) { asked() } else { first },
        .Ok(_) -> first,
    }
}

A
# draft
ed('std-c/src/draft.av',
"use \@std.engine.hash.{EngineHash, hash_of_words}\n", "use \@std.engine.hash.{EngineHash}\n",
"use \@std.engine.engine.{in_force}", "use \@std.engine.engine.{asked_while_lost, in_force}",
"//! WHAT CLANG WRITES, KEPT: an object or a library, a blob of the engine's store placed as a file of its own.",
"//! WHAT CLANG WRITES, KEPT: an object or a library, a blob of the engine's store. An answer names the blob and never a\n//! file: where it stands is asked of the store as a tool is about to read it.",
<<'A', <<'B',
/// A blob the store keeps and where it stands as a file: what an object and a library are.
export type CKept = { path: string, blob: EngineHash }

/// The draft at `draft` kept in the engine's store and placed, the draft gone.
export fn kept_draft(draft: string) -> Result<CKept, CRefusal> {
    let blob? = in_force().kept_draft(draft) else { fail CRefusal.Unplaced(draft) }
    placed(blob)
}

/// The blob of the words `high` and `low` where the store places it: one gone is placed again.
export fn placed_again(high: int, low: int) -> Result<CKept, CRefusal> { placed(hash_of_words(high, low)) }

/// What `asked` answers, asked again once where the store lost the blob it names: missing it let its answer go, so the
/// second ask makes it again.
export fn asked_while_lost<T>(asked: fn() -> Result<T, CRefusal>) -> Result<T, CRefusal> {
    let first = asked()
    match first { .Err(.Unheld(_)) -> asked(), rest -> first }
}

/// The blob `blob` placed as a file of its own; refused where the store holds no such blob or cannot write its file.
fn placed(blob: EngineHash) -> Result<CKept, CRefusal> {
    match in_force().placed(blob) {
        .At(at) -> .Ok(CKept { path: at.of, blob: blob }),
A
/// The draft at `draft` kept in the engine's store, the draft gone.
export fn kept_draft(draft: string) -> Result<EngineHash, CRefusal> {
    let blob? = in_force().kept_draft(draft) else { fail CRefusal.Unplaced(draft) }
    .Ok(blob)
}

/// Where the blob `named` answers stands as a file of its own, made again where the store had lost it.
export fn file_of(named: fn() -> Result<EngineHash, CRefusal>) -> Result<string, CRefusal> {
    asked_while_lost(() -> placed(named()?), it is .Unheld)
}

/// The blob `blob` placed as a file of its own; refused where the store holds no such blob or cannot write its file.
fn placed(blob: EngineHash) -> Result<string, CRefusal> {
    match in_force().placed(blob) {
        .At(at) -> .Ok(at.of),
B
);
# object
ed('std-c/src/object.av',
"use draft.{CKept, asked_while_lost, dropped, kept_draft, placed_again, taken_text}", "use draft.{dropped, file_of, kept_draft, taken_text}",
<<'A', <<'B',
/// What a unit compiles to: where its object stands, and the blob it is in the engine's store. Sealed, so one comes
/// from a compile and from nowhere else.
@sealed
@Encoded
@Saved
export type CObject = { path: string, high: int, low: int }
A
/// What a unit compiles to: the blob it is in the engine's store. Sealed, so one comes from a compile and from nowhere
/// else.
@sealed
@Encoded
@Saved
export type CObject = { high: int, low: int }
B
<<'A', <<'B',
    /// What it compiles to, its object standing: one whose blob the store lost was let go as it was missed, so asked again
    /// it is compiled again.
    fn object() -> Result<CObject, CRefusal> {
        asked_while_lost(() -> standing(unit_object(self)))
    }
}

/// The object a compile answered, standing: one gone is placed again from its blob.
export fn standing(made: Result<CObject, CRefusal>) -> Result<CObject, CRefusal> {
    let o = made?
    object_of(placed_again(o.high, o.low)?)
}

/// Where each of `objects` stands, placed now: a path an object was answered with may name a file gone since.
export fn standing_paths(objects: List<CObject>) -> Result<List<string>, CRefusal> { .Ok([(placed_again(o.high, o.low)?).path for o in objects]) }

/// The object a kept blob is.
fn object_of(k: CKept) -> CObject { CObject { path: k.path, high: k.blob.high, low: k.blob.low } }
A
    /// What it compiles to.
    fn object() -> Result<CObject, CRefusal> { unit_object(self) }

    /// Where its object stands as a file, for a tool that reads files: compiled again where the store had lost it.
    fn object_file() -> Result<string, CRefusal> { file_of(() -> .Ok((self.object()?).blob())) }
}
B
"    let object = object_of(kept_draft(draft)?)\n", "    let blob = kept_draft(draft)?\n",
"    object\n}\n\n/// Why a compile", "    CObject { high: blob.high, low: blob.low }\n}\n\n/// Why a compile",
);
# library
ed('std-c/src/library.av',
"//! the engine, kept by the objects it is made of, and a blob of its store, so the same objects make one blob on every\n//! checkout.",
"//! the engine that reads each unit's object, and a blob of its store, so it is kept while no object moves and the same\n//! objects make one blob on every checkout.",
"use draft.{CKept, asked_while_lost, dropped, kept_draft, placed_again}", "use draft.{dropped, file_of, kept_draft}",
"use object.{CObject, standing_paths}\n", "",
"use way.{CWay}\n", "use unit.{CUnit}\nuse way.{CWay}\n",
"use \@std.engine.marks.{question}\n", "use \@std.engine.hash.{EngineHash, hash_of_words}\nuse \@std.engine.marks.{question}\n",
"/// A library of C: where the file a link names or a run opens stands, and the blob it is in the engine's store. Sealed,\n/// so one is made of objects alone.",
"/// A library of C: the blob it is in the engine's store. Sealed, so one is made of objects alone.",
"export type CLibrary = { path: string, high: int, low: int }\n", <<'B',
export type CLibrary = { high: int, low: int }

impl CLibrary {
    /// The blob it is.
    fn blob() -> EngineHash { hash_of_words(self.high, self.low) }

    /// What it is made of, as one digest: its blob's name.
    fn digest() -> string { self.blob().spelled() }
}
B
<<'A', <<'B',
/// The library of `objects`, its file standing: one gone is placed again from its blob, and one
/// the store lost made again.
export fn library_of(objects: List<CObject>, linkage: CLinkage, way: CWay) -> Result<
    CLibrary,
    CRefusal,
> {
    asked_while_lost(() -> library_standing(objects, linkage, way))
}

/// The library of `objects` as a kept answer names it, placed: refused where the store lost it, and then let go.
fn library_standing(objects: List<CObject>, linkage: CLinkage, way: CWay) -> Result<
    CLibrary,
    CRefusal,
> {
    let made = library_made(objects, linkage, way)?
    library(placed_again(made.high, made.low)?)
}

/// The library a kept blob is.
fn library(k: CKept) -> CLibrary { CLibrary { path: k.path, high: k.blob.high, low: k.blob.low } }

/// A REFUSAL IS NEVER KEPT: what would lift it is nothing the refusal read.
@question
fn library_made(objects: List<CObject>, linkage: CLinkage, way: CWay) -> Result<CLibrary, CRefusal> {
    let made = linked(objects, linkage, way)
    if made is .Err { let _ = this_run() }
    made
}

/// The library of `objects` made, kept in the store.
fn linked(objects: List<CObject>, linkage: CLinkage, way: CWay) -> Result<CLibrary, CRefusal> {
    let clang = Clang.found(way)?
    let paths = standing_paths(objects)?
A
/// Where the library of the objects of `units` stands as a file: made again where the store had lost it.
export fn library_file_of(units: List<CUnit>, linkage: CLinkage, way: CWay) -> Result<string, CRefusal> {
    file_of(() -> .Ok((library_of(units, linkage, way)?).blob()))
}

/// The library of the objects of `units`. A REFUSAL IS NEVER KEPT: what would lift it is nothing the refusal read.
@question
export fn library_of(units: List<CUnit>, linkage: CLinkage, way: CWay) -> Result<CLibrary, CRefusal> {
    let made = linked(units, linkage, way)
    if made is .Err { let _ = this_run() }
    made
}

/// The library of the objects of `units` made, kept in the store.
fn linked(units: List<CUnit>, linkage: CLinkage, way: CWay) -> Result<CLibrary, CRefusal> {
    let clang = Clang.found(way)?
    let paths = [u.object_file()? for u in units]
B
"    library(kept_draft(draft)?)\n", "    let blob = kept_draft(draft)?\n    CLibrary { high: blob.high, low: blob.low }\n",
);
ed('std-c/src/symbols.av',
"use object.{CObject, standing_paths}\n", "",
"use way.{CWay}\n", "use unit.{CUnit}\nuse way.{CWay}\n",
<<'A', <<'B',
/// Every name `objects` define for another to use; absent where nothing here reads an object.
export fn defined_by(objects: List<CObject>, way: CWay) -> List<string>? {
    if objects.is_empty() { return [] }
    names_defined(objects, way)
}

/// The names `objects` define, as `nm` says them; the objects' names are what they are made of. Absent where it reads
/// none, which is never kept: an `nm` that comes to stand is nothing this read.
@question
fn names_defined(objects: List<CObject>, way: CWay) -> List<string>? {
A
/// Every name the objects of `units` define for another to use; absent where nothing here reads an object.
export fn defined_by(units: List<CUnit>, way: CWay) -> List<string>? {
    if units.is_empty() { return [] }
    names_defined(units, way)
}

/// The names the objects of `units` define, as `nm` says them. Absent where it reads none, which is never kept: an `nm`
/// that comes to stand is nothing this read.
@question
fn names_defined(units: List<CUnit>, way: CWay) -> List<string>? {
B
"symbols_said(objects) else", "symbols_said(units) else",
"/// `nm` run over `objects`.\nfn symbols_said(objects: List<CObject>)", "/// `nm` run over the objects of `units`.\nfn symbols_said(units: List<CUnit>)",
"    let paths = standing_paths(objects) catch _e -> { return null }\n", "    let paths = [p for u in units for p in [u.object_file() catch _e -> { return null }]]\n",
);
ed('std-c/src/package.av',
"library_of}\nuse object", "library_file_of, library_of}\nuse object",
<<'A', <<'B',
    /// The objects that were made.
    fn made() -> List<CObject> { [o for r in self.objects() for o in made_of(r)] }

A
    /// Where each of its objects stands as a file, for a tool that reads files, or what was refused.
    fn object_files() -> List<Result<string, CRefusal>> {
        let _ = self.objects()
        self.units().map(it.object_file())
    }

B
<<'A', <<'B',
        let empty = self.unfilled()
        if empty != null { fail empty! }
        let objects = [o? for o in self.objects()]
        library_of(objects, linkage, self.way)
    }

    /// Every name it defines for another to use; absent where nothing here reads an object.
    fn defines() -> List<string>? { defined_by(self.made(), self.way) }
}
A
        library_of(self.compiled()?, linkage, self.way)
    }

    /// Where that library stands as a file.
    fn library_file(linkage: CLinkage) -> Result<string, CRefusal> {
        library_file_of(self.compiled()?, linkage, self.way)
    }

    /// Its units, each compiled; refused where one is, or where it holds no C file.
    fn compiled() -> Result<List<CUnit>, CRefusal> {
        let empty = self.unfilled()
        if empty != null { fail empty! }
        let refused? = self.refusals().first() else { return .Ok(self.units()) }
        fail refused
    }

    /// Every name it defines for another to use; absent where nothing here reads an object.
    fn defines() -> List<string>? {
        let objects = self.objects()
        defined_by([u for i, u in self.units() if objects[i] is .Ok], self.way)
    }
}
B
"/// The object a compile made, as a list of none or one.\nfn made_of(r: Result<CObject, CRefusal>) -> List<CObject> { match r { .Ok(o) -> [o], .Err(_) -> [] } }\n\n", "",
);
