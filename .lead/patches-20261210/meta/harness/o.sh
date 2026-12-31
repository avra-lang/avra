sed 's#meta-lane/te#meta-lane/tr#' specte.sh > spto.sh; PKG=avra3 SPECS=src/tests/generators_spec.av sh spto.sh 2>&1 | tail -8
