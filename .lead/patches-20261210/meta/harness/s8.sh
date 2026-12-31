cd ~/.avra/meta-lane; WHICH=spect8 LIST="${1:-compaction store}" N=${2:-90} timeout 172 sh ~/.avra/xk/light.sh 150 sh all7a.sh 2>&1 | grep -vE '^avra: wait|^$|help|╰|╭|·|───╯|rerun'
