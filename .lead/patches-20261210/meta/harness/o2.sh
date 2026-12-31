W=$HOME/.avra/meta-lane/tr; L=$HOME/projects/tristanMatthias/avra
cp -Rc $HOME/.avra/meta-lane/tr $HOME/.avra/meta-lane/trh 2>/dev/null
cp -c $L/packages/avra3/src/generators.av trh/packages/avra3/src/generators.av
sed 's#meta-lane/te#meta-lane/trh#' specte.sh > spth.sh; PKG=avra3 SPECS=src/tests/generators_spec.av sh spth.sh 2>&1 | tail -8
