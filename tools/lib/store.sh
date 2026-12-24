# ONE STORE SETTING FOR EVERY MAC RUN: the machine's store, named once where a run starts. A job or runner that named
# its own store keeps it; on a Mac with none named, it is the shared store. Never the compiler's own fallback under
# ~/.avra/cache: nothing ages that path, and runs with no setting fill it until the disk does.
# Sourced by every entry script a run starts from (`./avra`, `./wisp2`); a tool never sets the store itself.
if [ "$(uname -s)" = Darwin ] && [ -z "${AVRA_MACHINE_STORE_DIR:-}" ] && [ -n "${HOME:-}" ]; then
    AVRA_MACHINE_STORE_DIR="$HOME/.avra/shared-store"
    export AVRA_MACHINE_STORE_DIR
fi
