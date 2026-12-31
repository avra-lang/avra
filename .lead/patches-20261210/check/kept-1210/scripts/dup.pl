# every name declared twice: at a module's top, or as a method of one type over its package
use strict; my (%top,%m,%im);
for my $f (@ARGV){ my $test=$f=~m{/tests/}; (my $mod=$f)=~s{/[^/]+$}{}; (my $pkg=$f)=~s{(packages/[^/]+).*}{$1}; open my $h,'<',$f; my($impl,$ln,$depth); while(<$h>){ $ln=$.;
 if(/^(export )?(?:extern )?(?:once |mut )*(fn|type|enum|const|trait|component|alias) (\w+)/){ push @{$top{"$mod $3"}},"$f:$ln".($1?' export':'') }
 if(/^(?:export )?impl(?:<[^>]*>)? (?:(\w+)(?:<.*?>)? for )?(\w+)/){ $impl=($1//'')." $2" }
 elsif(/^}/){ $impl=undef }
 if(defined $impl && /^    (?:mut |static |once )*fn (\w+)/){ push @{$m{"$pkg ".($test?$f:'')." $impl.$1"}},"$f:$ln" }
 if(/^(?:use .*\{|    )/){ } } }
for(sort keys %top){ my @a=@{$top{$_}}; next if @a<2; next if !grep{/export/}@a and do{my%s;!grep{(my$x=$_)=~s/:.*//;$s{$x}++}@a}; print "TOP $_: @a\n" }
for(sort keys %m){ print "METHOD $_: @{$m{$_}}\n" if @{$m{$_}}>1 }
