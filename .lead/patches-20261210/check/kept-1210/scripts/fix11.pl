sub ed { my($f,@p)=@_; local $/; open F,"<",$f or die $f; my $t=<F>; close F; while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; die "$n in $f: $a" unless $n==1; $t=~s/\Q$a\E/$b/; } open F,">",$f; print F $t; close F }
ed("packages/std-syntax/src/items.av",
"                let next = if i + 1 < items.length { items[i + 1].from } else { text.length }
                let between = self.lexicon.lexed(text.substring(items[i].to, next))
                cells.push(cell(items[i].ended_by, kinds.length))
                kinds = kinds.concat([items[i].ended_by]).concat(between.kinds.drop(1).map(self.lexicon.quieted(it)))
                ends = ends.concat(between.ends.map(it + items[i].to))
            }
        }
",
"                cells.push(cell(items[i].ended_by, kinds.length))
                kinds.push(items[i].ended_by)
                if i + 1 < items.length { ends.push(items[i + 1].from) }
            }
        }
        let last = items.last()!
        if last.ended_by >= 0 {
            let after = self.lexicon.lexed(text.substring(last.to, text.length))
            kinds = kinds.concat(after.kinds.drop(1).map(self.lexicon.quieted(it)))
            ends = ends.concat(after.ends.map(it + last.to))
        }
");
ed("packages/std-syntax/src/lexicon.av","    /// The kind past the last token.
","    /// The kind a break no line ends at is read as: the first trivia; none where the language has none.
    fn quiet() -> SyntaxTokenId? { (0..self.trivia.length).find(self.trivia[it]) }

    /// The kind `k` as it reads where no line ends.
    fn quieted(k: SyntaxTokenId) -> SyntaxTokenId { if self.breaks[k] { self.quiet() ?? k } else { k } }

    /// The kind past the last token.
");
ed("packages/std-syntax/src/layout.av","let quiet? = (0..lex.trivia.length).find(lex.trivia[it]) else","let quiet? = lex.quiet() else");
ed("packages/std-avra/src/types.av",
"file holds them, `sizes[k]` entries of piece `k` as meant, a break between each two pieces typed as nothing","file holds them, `sizes[k]` entries of piece `k` as meant, the break that ends a piece typed as nothing",
"    let last = pieces.length - 1\n    AvraTypes {","    AvraTypes {",
"if k < last { [param_type(0)] }","if pieces[k].item.ended_by >= 0 { [param_type(0)] }",
"if k < last { [null] }","if pieces[k].item.ended_by >= 0 { [null] }");
ed("packages/std-avra/src/tests/cut_spec.av",
"~    2,~]~\",","~    2,~]\",",
"    then \"a source of trivia alone",
"    then \"an item ends at its last token and what follows it on its line: text after the last item is no item's\" {
        let one = \"fn a() { 1 } // its own\"
        all_of(
            [
                same(cut(\"\${one}\\n\").join(\"|\"), one),
                same(cut(\"\${one}\\n\\n// loose\\n\").join(\"|\"), one),
                same(cut(\"\${one}\\n\\nfn b() { 2 }\\n\").join(\"|\"), \"\${one}|\\nfn b() { 2 }\"),
            ],
        )
    }
    then \"a source of trivia alone",
"                attacked(\"// only\\n// comments\\n\"),","                attacked(\"// only\\n// comments\\n\"),
                attacked(\"fn a() { 1 } // its own\\n\\n\\n// loose\\n/// one\\n   \"),
                attacked(\"fn a() { 1 }   \"),",
"1 false true | 0 false true\"","1 false true | 0 false true | 1 false true | 1 false true\"",
"                ),
            ],
        )
    }
}

const SAMPLE","                ),
                same(joined(\"\${SAMPLE}\\n// loose\\n\\n\"), \"true true true true\"),
            ],
        )
    }
}

const SAMPLE");
