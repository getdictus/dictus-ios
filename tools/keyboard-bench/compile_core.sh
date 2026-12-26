# compile_core <build folder> <swiftc flags...>: DictusCore as <build folder>/libDictusCore.a and
# DictusCore.swiftmodule, on every core. Sourced by the benches, never run. ROOT is the checkout.
#
# swiftc alone compiles the 474 files one after the other. Batch mode shares them between the
# cores, and each file is still optimised on its own, as before. Compiling and archiving are two
# commands on purpose: asked for the library in one, batch mode (Swift 6.4.2) archives before the
# files are compiled and leaves an empty library, without an error.
compile_core() {
    local build="${1:?compile_core: no build folder}" source
    local sources=() objects=()
    shift
    while IFS= read -r source; do
        sources+=("$source")
        source="${source##*/}"
        objects+=("${source%.swift}.o")
    done < <(find "$ROOT/DictusCore/Sources/DictusCore" -name '*.swift' | sort)
    mkdir -p "$build/core" || return 1
    build="$(cd "$build" && pwd)" || return 1
    # The objects are named one by one: one left by a file since deleted is never archived.
    (cd "$build/core" \
        && xcrun swiftc "$@" -enable-batch-mode -j "$(sysctl -n hw.ncpu)" -parse-as-library \
            -module-name DictusCore -emit-module -emit-module-path "$build/DictusCore.swiftmodule" \
            -c "${sources[@]}" \
        && xcrun libtool -static -o "$build/libDictusCore.a" "${objects[@]}")
}
