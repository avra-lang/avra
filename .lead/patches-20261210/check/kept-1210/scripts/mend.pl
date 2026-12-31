undef $/; my $f="packages/std-avra/src/package.av"; open F,$f; $_=<F>; close F; my $n=0;
open R,"packages/std-avra/src/package.av.rej"; my $r=<R>; close R;
my ($h1,$h2)=split /^\@\@ -2316.*\n/m,$r; 
sub plus { join "", map { s/^.//r } grep { /^[+]/ } split /^/, $_[0] }
# first hunk
my $a=index($_,"    /// What each definition of the file `file` standing alone is refused before it lowers"); my $b=index($_,"    \@question\n    fn definition_refused(");
die "a" if $a<0||$b<0;
my $new=join "", map { s/^[+ ]//r } grep { /^[+ ]/ } split /^/, $h1;
$new =~ s/^.*?(?=    \/\/\/ What the file `file` is refused)//s; $new =~ s/    \@question\n    fn definition_refused.*//s;
$new =~ s/\[made\[k\] for k, faces in self\.item_faces\(file\) if faces\.any\(\(f\) -> stands_alone\(f\.declared\.kind\)\)\]/[d for i, d in made if stands_alone(i.declared.kind)]/ or die "c";
substr($_,$a,$b-$a)=$new; 
s/if self\.owner\(file\) != null \{ return unread_of\(t\) \}/if self.owner(file) != null || !unread_of(t).is_empty() { return [] }/ or die "d";
# second hunk
my ($p1,$p2)=split /^ \/\/\/ A refusal standing.*\n/m,$h2;
my $m1=plus($p1); s/(type AvraPackageFile.*?\n(?:.*?\n)*?impl AvraPackageFile \{\n(?:    .*\n|\n)*?)\}\n/$1$m1}\n/ or s/(\nimpl AvraPackageFile \{\n(?:    .*\n|\n)*?)\}\n/$1$m1}\n/ or die "e";
my $m2=plus($p2); $m2 =~ s/^\@Encoded\n//;
s/(export type AvraPlacedSaid = .*\n)/$1$m2/ or die "g";
open F,">$f.new"; print F $_; close F; rename "$f.new",$f;
$f="packages/std-avra/src/reached.av"; open F,$f; $_=<F>; close F;
s/self\n\s*\.hosts_apart\(\)\n\s*\.concat\(self\.laws_placed\(\)\)\n\s*\.concat\(self\.own_refused\(AvraSourceFile\.Written\(path\)\)\)/self.laws_placed().concat(self.own_refused(AvraSourceFile.Written(path)))/ or die "h";
open F,">$f.new"; print F $_; close F; rename "$f.new",$f;
