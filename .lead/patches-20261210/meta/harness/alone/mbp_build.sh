# the tool built here by this machine's shared builder, over a store of its own
R=$HOME/avra-runs; L=$R/meta-sweep/alone; mkdir -p $L/sta; cd $L/prog || exit 1; export LLVM_PREFIX=$HOME/llvm23 PATH=$HOME/llvm23/bin:/usr/local/bin:$PATH
AVRA_MACHINE_STORE_DIR=$L/sta AVRA_WORK_AHEAD_CORES=2 AVRA_STD=$R/meta-alone-tree/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=$HOME/llvm23/lib AVRA_HOT_LEAVES=1 perl -e 'alarm 900; exec @ARGV' $R/shared-builder $PWD 2>&1 | head -30 | cut -c1-250
ls -la $(find build -type f -perm +111); find $L/sta -delete
