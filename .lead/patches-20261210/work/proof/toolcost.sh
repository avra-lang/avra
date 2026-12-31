# groups: the compiler's own modules, compiled one a unit, by twenties, by home and by hundreds, level 2
cd $HOME/.avra/work-lane/obj; find groups.out -delete 2>/dev/null
for s in one.home twenty.homes; do echo "== $s, $(wc -l < $s) units"
./group $s - "one a unit" each 2 1 0 0  "one a unit, machine held" each 2 1 0 1  "one a unit, no leaves" each 2 0 0 0  "one a unit, nothing carried" each 2 1 1 0  "one a unit, neither" each 2 0 1 0  "one a unit, empty bodies" each 2 0 2 0  "by home" group 2 1 0 0  "by home, no leaves" group 2 0 0 0
./group $s.100 - "by hundreds" group 2 1 0 0; ./group $s.20 - "by twenties" group 2 1 0 0; done 2>&1 | tee groups.out; { echo "== shapes"; ./group shapes.all - "every module" each 2 1 0 0; ./group shapes.first - "one of each shape" each 2 1 0 0; } | tee -a groups.out; echo GROUPS DONE
