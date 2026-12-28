# remove_own <folder> <name>: how run.sh deletes, and the only way it does. Sourced, never run.
#
# Deletes one regular file that run.sh writes itself, by name, from the bin folder of its own
# build. An empty or unset path, another name, a folder that resolves anywhere else, or a
# link: nothing is deleted and the script stops. ROOT is the checkout.
remove_own() {
    local folder="${1:?remove_own: no folder}" name="${2:?remove_own: no name}" root real path
    root="$(cd "${ROOT:?remove_own: no ROOT}" && pwd -P)" || exit 1
    case "$name" in
        keyboard-bench|commit) ;;
        *) echo "remove_own: $name is not a file of the bench" >&2; exit 1 ;;
    esac
    [[ -d "$folder" ]] || { echo "remove_own: no folder $folder" >&2; exit 1; }
    real="$(cd "$folder" && pwd -P)" || exit 1
    case "$real" in
        "$root/build/keyboard-bench/bin"|"$root/build/keyboard-bench-debug/bin") ;;
        "$root/build/keyboard-bench-lm/bin"|"$root/build/keyboard-bench-debug-lm/bin") ;;
        *) echo "remove_own: $real is not the bench's bin folder" >&2; exit 1 ;;
    esac
    path="${real:?}/${name:?}"
    if [[ -L "$path" ]]; then echo "remove_own: $path is a link" >&2; exit 1; fi
    [[ -e "$path" ]] || return 0
    [[ -f "$path" ]] || { echo "remove_own: $path is not a file" >&2; exit 1; }
    rm -- "${path:?}"
}
