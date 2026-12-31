use strict; sub ed{my($f,@p)=@_; local $/; open my $h,'<',$f or die $f; my $t=<$h>; close $h; while(@p){my($a,$b)=splice @p,0,2; my $n=()=$t=~/\Q$a\E/g; die "$f: $n of: $a" if $n!=1; $t=~s/\Q$a\E/$b/} open $h,'>',$f; print $h $t}
ed('avra3/src/generators.av',
"    TOOL_CODES,\n","",
"use \@std.process.at_once","/// The word that asks for the code hash of each fn a program asks one of, and nothing linked.\nexport const CODES: string = \"--codes\"\n\nuse \@std.process.at_once",
"self.planned_as(tool_program(g.known), g.asks.map(it.package), named)\n","self.planned_as(tool_program(g.known), g.asks.map(it.package), named, [])\n",
"    /// The build of the tool `program` is, over generators the packages `generating` declare, named by `named`.
    fn planned_as(program: string, generating: List<string>, named: string) -> ToolPlan {",
"    /// The build of the tool `program` is, over generators the packages `generating` declare, named by `named`, asked as
    /// `words` say.
    fn planned_as(
        program: string,
        generating: List<string>,
        named: string,
        words: List<string>,
    ) -> ToolPlan {",
"cmd(this_program(), [dir])","cmd(this_program(), [dir].concat(words))",
"each package's calls said by a tool of their own: none where that tool
    /// does not stand.","each package's calls asked of the build of a tool
    /// of their own, which says them and links nothing: none where its source is refused.",
"                        own.map(it.generator.name).distinct().join(\", @\"),
                    )","                        own.map(it.generator.name).distinct().join(\", @\"),
                        [CODES],
                    )",
"self.codes_said(build) for","codes_said(build) for",
);
{local $/; my $f='avra3/src/generators.av'; open my $h,'<',$f; my $t=<$h>; close $h;
$t=~s{    /// The code each call of the tool `build` made reaches, as it says them.*?\n    \}\n\n(?=    /// What the tool `binary` makes)}{}s or die 1;
# const below imports
$t=~s{(/// The word that asks for the code hash.*?"--codes"\n\n)(use \@std.process.at_once[^\n]*\n\n)}{$2$1}s or die 2;
$t=~s{(/// What each of `asks` makes, in order, the asks `key` names alike one group)}{/// The code each call reaches, as the build `b` of their tool says them, a line each: none where it ended short.
fn codes_said(b: ToolBuild) -> List<string> { match b { .Standing(said) -> said.split("\\n"), .Refused(_) or .Stopped(_) -> [] } }

$1} or die 3; open $h,'>',$f; print $h $t}
ed('std-avra/src/generated.av',
"        \"let codes = env(\\\"\${TOOL_CODES}\\\")\",
        \"if codes == null { asked(env(\\\"\${TOOL_ASKS}\\\")!) } else {\",
        \"    let _ = write_text(codes!, [\${(0..calls.length).map((i) -> \"code_hash(call_\${i}) ?? \\\"\\\"\").join(\", \")}].join(\\\"\\\\n\\\")) catch \\\"\\\"\",
        \"}\",
","        \"let _ = [\${(0..calls.length).map((i) -> \"code_hash(call_\${i})\").join(\", \")}]\",
        \"asked(env(\\\"\${TOOL_ASKS}\\\")!)\",
",
"/// The program over the calls `calls`: asked their codes, it writes the code hash of each; else it reads its asks one at a
/// time,","/// The program over the calls `calls`: it names the code of each, which a build of it says, then reads its asks one at a
/// time,");
ed('std-avra/src/code_hash.av',
"    /// The code hash of the fn `target` in the program at `path`.",
"    /// The code hash of each fn the entry of the program at `path` asks one of, in the order it asks: none where a
    /// source it reads is refused.
    fn codes_asked(path: string) -> List<string>? {
        if !self.program_refused(path).is_empty() { return null }
        let hashes = self.code_hashes(path)
        self.entry_code(path).targets.map(hashes.get(it)!)
    }

    /// The code hash of the fn `target` in the program at `path`.");
