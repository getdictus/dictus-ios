# Head 2b0fb8e2f01fc2158469c7be5d1a64b1d9b70398, 2026-12-29

- `script-stalls/`: `stall.py <curate_en_dictionary.py> <empty dir> 110` runs the script against a local HTTP server with small fake files. `before.txt` is the script of `1af65da38^`, `after.txt` the one of this head (unchanged since `1af65da38`). A run still alive after 110 s is stopped and reported as BLOCKED.
  - `fail+stall`, `fail+silent`: one shard fails while another keeps its connection open.
  - `stall`, `scowl-stall`: a download that stops sending data. `no-tls-answer`: a server that never answers the handshake.
  - `slow`: 2 KB/s with a 25 s silence, which must still succeed.
  - `scowl-swap`: two cold-cache runs, a wrong archive served to the second. `scowl-badcache`: an archive already bad in the cache.
- `script-stalls/races.txt`, `fail.txt`: the earlier checks (`scripts/races.py`, `scripts/fail.py`) on this head.
- `swift-test-tail.txt`: the whole `swift test` run.
