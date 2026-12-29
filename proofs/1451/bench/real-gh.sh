#!/bin/bash
# real-gh.sh REPO REVIEWED2_REV WORK — the real gh, blocked by a proxy that never answers.
# Reads only. Everything runs in a sandbox that allows no network but this machine's own.
set -u
REPO=$1 REV=$2 WORK=$3
BENCH=$(cd "$(dirname "$0")" && pwd)
if [ -z "${BOXED:-}" ]; then
  BOXED=1 exec sandbox-exec -p '(version 1)(allow default)(deny network-outbound (remote ip))(allow network-outbound (remote ip "localhost:*"))' "$0" "$@"
fi
python3 -u "$BENCH/silent-proxy.py" >"$WORK/proxy.log" & PROXY=$!
trap 'kill $PROXY 2>/dev/null' EXIT
until PORT=$(head -1 "$WORK/proxy.log") && [ -n "$PORT" ]; do sleep 0.1; done
mkdir "$WORK/gh-config"
export GH_TOKEN=fake-value-for-the-bench GH_CONFIG_DIR=$WORK/gh-config GH_REPO=bench-owner/bench-repo GH_NO_UPDATE_NOTIFIER=1
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_TERMINAL_PROMPT=0
export GIT_AUTHOR_NAME=bench GIT_AUTHOR_EMAIL=bench@example.invalid GIT_COMMITTER_NAME=bench GIT_COMMITTER_EMAIL=bench@example.invalid
export HTTPS_PROXY=http://127.0.0.1:$PORT HTTP_PROXY=http://127.0.0.1:$PORT NO_PROXY=
unset https_proxy http_proxy no_proxy ALL_PROXY all_proxy
echo "gh: $(command -v gh), $(gh --version | head -1); proxy on 127.0.0.1:$PORT"
echo "## control: nothing can leave this machine"
if curl -sS -m 5 --noproxy '*' -o /dev/null https://api.github.com 2>&1; then echo "UNSAFE: GitHub was reached"; exit 1; fi
if curl -sS -m 5 --noproxy '*' -o /dev/null https://1.1.1.1 2>&1; then echo "UNSAFE: the network was reached"; exit 1; fi
if curl -sS -m 3 -o /dev/null https://api.github.com 2>&1; then echo "UNSAFE: the proxy answered"; exit 1; fi
echo "=== OK: direct connections are refused, and the proxy does not answer"

# processes under PID, whatever their depth
tree() { local c; for c in $(pgrep -P "$1"); do echo "$c"; tree "$c"; done; }
# how many of these PIDs are gh (`ps` is refused in the sandbox)
count_gh() { local n=0 g; for g in $(pgrep -x gh); do case " $* " in *" $g "*) n=$((n + 1)) ;; esac; done; echo $n; }
BAD=0
# measure TITLE CAP MIN MAX CMD... — run CMD, killed at CAP seconds, and check its duration
measure() {
  local title=$1 cap=$2 min=$3 max=$4 start took pids="" n left=0 seen=0 how="ended by itself" main rc; shift 4
  start=$(date +%s); "$@" >"$WORK/$title.out" 2>&1 & main=$!
  while kill -0 $main 2>/dev/null; do
    if [ $(($(date +%s) - start)) -ge "$cap" ]; then how="STILL RUNNING, killed by the bench"; pids="$main $(tree $main)"; break; fi
    # watched all along: on a busy Mac gh can take more than 2 s to start
    pids=$(echo $pids $main $(tree $main) | tr " " "\n" | sort -un); n=$(count_gh $pids); [ "$n" -le "$seen" ] || seen=$n
    sleep 0.2
  done
  took=$(($(date +%s) - start))
  if [ "$how" = "ended by itself" ]; then
    sleep 0.5; left=$(count_gh $pids)
    wait $main; rc=$?
  else
    # shellcheck disable=SC2086
    kill -KILL $pids 2>/dev/null; wait $main 2>/dev/null; rc=killed
  fi
  echo "## $title"; sed 's/^/  /' "$WORK/$title.out"
  echo "  after $took s: $how (exit $rc); gh processes seen: $seen, left at the end: $left"
  if [ $took -ge "$min" ] && [ $took -le "$max" ] && [ $seen -gt 0 ] && [ $left = 0 ]; then echo "=== OK: as expected"; else echo "=== BAD: expected $min to $max s and no gh left"; return 1; fi
}
read_only() { # reviewed2|after — the script's own time limit, 3 s, on a real gh read
  if [ "$1" = reviewed2 ]; then
    eval "$(git -C "$REPO" show "$REV:scripts/promote-to-appstore.sh" | awk '/^read_api\(\)/{p=1} p{print} p&&/^}/{exit}')"
    read_api 3 repos/bench-owner/bench-repo --jq .id
  else
    eval "$(awk '/^bounded\(\)/{p=1} p{print} p&&/^}/{exit}' "$REPO/scripts/promote-to-appstore.sh")"
    bounded 3 gh api repos/bench-owner/bench-repo --jq .id
  fi
}
whole() { # reviewed2|after — the whole script on a throwaway repository: it stops at its first read
  local d=$WORK/$1; mkdir -p "$d"; git init -q --bare -b main "$d/origin.git"; git init -q -b main "$d/clone"; cd "$d/clone" || return 1
  git remote add origin "$d/origin.git"; mkdir scripts DictusApp; cp "$REPO/scripts/wait-for.sh" scripts/
  if [ "$1" = reviewed2 ]; then git -C "$REPO" show "$REV:scripts/promote-to-appstore.sh" >scripts/promote-to-appstore.sh
  else cp "$REPO/scripts/promote-to-appstore.sh" scripts/; fi
  printf '<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleShortVersionString</key><string>1.1</string></dict></plist>\n' >DictusApp/Info.plist
  git add .; git commit -qm x; git tag build/7; git push -q origin main build/7
  [ "$(git remote get-url origin)" = "$d/origin.git" ] || return 1
  git -C "$d/origin.git" show-ref >"$d/refs"
  echo n | sh scripts/promote-to-appstore.sh 7
}
J=()
(measure "reviewed2: a read limited to 3 s" 12 12 14 read_only reviewed2) >"$WORK/1" 2>&1 & J+=($!)
(measure "after: a read limited to 3 s" 12 3 5 read_only after) >"$WORK/2" 2>&1 & J+=($!)
(measure "reviewed2: whole script, first read" 40 40 42 whole reviewed2) >"$WORK/3" 2>&1 & J+=($!)
(measure "after: whole script, first read limited to 30 s" 40 30 38 whole after) >"$WORK/4" 2>&1 & J+=($!)
for P in "${J[@]}"; do wait "$P" || BAD=1; done
cat "$WORK"/[1-4]
if git -C "$WORK/after/origin.git" show-ref | cmp - "$WORK/after/refs"; then echo "=== OK: the stopped script wrote nothing"; else echo "=== BAD: a ref changed"; BAD=1; fi
sleep 1; LEFT=$(lsof -nP -iTCP:"$PORT" -sTCP:ESTABLISHED | awk '$1 == "gh"')
if [ -z "$LEFT" ]; then echo "=== OK: no gh is still connected to the proxy"; else echo "=== BAD: $LEFT"; BAD=1; fi
echo "## what the proxy saw"; grep received "$WORK/proxy.log" | sort | uniq -c
kill $PROXY; wait $PROXY 2>/dev/null; if kill -0 $PROXY 2>/dev/null; then echo "=== BAD: proxy still running"; BAD=1; else echo "=== OK: proxy stopped"; fi
if [ $BAD = 0 ]; then echo "ALL AS EXPECTED"; else echo "SOME FAILED"; fi
exit $BAD
