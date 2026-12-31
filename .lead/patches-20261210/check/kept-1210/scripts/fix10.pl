sub ed { my($f,@p)=@_; local $/; open F,"<",$f or die $f; my $t=<F>; close F; while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; die "$n in $f: $a" unless $n==1; $t=~s/\Q$a\E/$b/; } open F,">",$f; print F $t; close F }
my $i="packages/std-syntax/src/items.av";
ed($i,
"/// An item of a source: the bytes from `from` to `to`, its leading trivia among them, and the kind of the break that
/// ends it (-1 for the last), which stands between it and the next.",
"/// An item of a source: the bytes from `from` to `to`, its leading trivia among them and what follows its last token on
/// its line, and the kind of the break that ends it — -1 where the source ends first. What stands after the last item's
/// break is no item's.",
"        let starts = [0].concat(cuts.map(laid.lexed.ends[it]))
        [SyntaxItem {
            from: s,
            to: if i < cuts.length { start_of(laid.lexed, cuts[i]) } else { text.length },
            ended_by: if i < cuts.length { laid.lexed.kinds[cuts[i]] } else { -1 },
        } for i, s in starts]",
"        let starts = [0].concat(cuts.map(laid.lexed.ends[it]))
        let breaks = cuts.concat(laid.ends.filter(it > last).take(1))
        [SyntaxItem {
            from: s,
            to: if i < breaks.length { start_of(laid.lexed, breaks[i]) } else { text.length },
            ended_by: if i < breaks.length { laid.lexed.kinds[breaks[i]] } else { -1 },
        } for i, s in starts]",
"    /// entries under one start node, the break that ends an item a token of its own between it and the next.",
"    /// entries under one start node, the break that ends an item a token of its own after it, and what stands after the
    /// last one's break trivia.",
"            if items[i].ended_by >= 0 {
                cells.push(cell(items[i].ended_by, kinds.length))
                kinds.push(items[i].ended_by)
                ends.push(items[i + 1].from)
            }
        }
",
"            if items[i].ended_by >= 0 {
                let next = if i + 1 < items.length { items[i + 1].from } else { text.length }
                let between = self.lexicon.lexed(text.substring(items[i].to, next))
                cells.push(cell(items[i].ended_by, kinds.length))
                kinds = kinds.concat([items[i].ended_by]).concat(between.kinds.drop(1).map(self.lexicon.quieted(it)))
                ends = ends.concat(between.ends.map(it + items[i].to))
            }
        }
");
