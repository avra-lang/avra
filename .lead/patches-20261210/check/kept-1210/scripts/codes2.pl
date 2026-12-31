use strict; sub ed{my($f,@p)=@_; local $/; open my $h,'<',$f or die $f; my $t=<$h>; close $h; while(@p){my($a,$b)=splice @p,0,2; my $n=()=$t=~/\Q$a\E/g; die "$f: $n of: $a" if $n!=1; $t=~s/\Q$a\E/$b/} open $h,'>',$f; print $h $t}
ed('std-avra/src/generated.av',
"/// The variable naming the file a tool writes the code each of its calls reaches to, a line each: one it names none by
/// reads its asks.
export const TOOL_CODES: string = \"AVRA_TOOL_CODES\"

","");
ed('std-avra/src/code_hash.av',"in the order it asks: none where a
    /// source it reads is refused.","in the order it asks: none where a
    /// source it reads is refused, or what it reaches does not stand.",
"if !self.program_refused(path).is_empty() { return null }","if !self.program_refused(path).is_empty() || !self.reached(path).stands { return null }");
ed('avra3/src/main.av',
"use generators.{STD_ROOT, runner}","use generators.{CODES, STD_ROOT, runner}",
"//! `avra3 <package> [--time] [--made <package>/<path>]`","//! `avra3 <package> [--time] [--made <package>/<path> | --codes]`",
"/// make, as its companion reads.
fn built(dir: string, std: string, shown: string?) -> Result<string, string> {",
"/// make, as its companion reads; or, where `words` ask them, the code hash of each fn its entry asks one of, a line each.
fn built(dir: string, std: string, words: List<string>) -> Result<string, string> {",
"    if shown != null { return .Ok(made_shown(shown!)) }
","    if words.get(0) == MADE && words.length > 1 { return .Ok(made_shown(words[1])) }
    if words.get(0) == CODES { return codes_said(me) }
",
"/// What the annotations of the file `file`, written","/// The code hash of each fn the entry of the program `me` names asks one of, a line each; why not, where none is said.
fn codes_said(me: AvraPackage) -> Result<string, string> {
    let entry? = me.entry() else { fail \"`\${me.name}` names no program\" }
    let said? = me.codes_asked(entry) else { fail me.program_refused(entry).join(\"\\n\") }
    .Ok(said.join(\"\\n\"))
}

/// What the annotations of the file `file`, written",
"/// What a build keeps between runs","/// The word that asks what a file's annotations make.
const MADE: string = \"--made\"

/// What a build keeps between runs",
"    let answer = over_store(
        dir,
        std,
        BUILT,
        () -> built(dir, std, if words.get(1) == \"--made\" { words.get(2) } else { null }),
    )
","    let answer = over_store(dir, std, BUILT, () -> built(dir, std, words.drop(1)))
");
