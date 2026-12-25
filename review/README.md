# After the review

M1 Pro, 16 GB, macOS 27.2.1. heavy.sh at 9e7ee597 unless a file name says otherwise.

`before-df941d71.txt`: the review checks on the reviewed version. `passN-*`: all passes, failed ones included. Passes 3 and 4 failed on time limits; 5, 6 and 7 are the three clean ones in a row.

## Hand-over delay, seconds

| pass | kind | delays |
|---|---|---|
| 1 | heavy | 0.106 0.101 0.085 0.084 0.085 0.120 0.109 0.096 0.203 0.250 0.114 0.135 0.154 0.107 0.108 0.111 0.178 0.151 0.158 1.726 |
| 1 | loop | 15.007 15.274 14.114 12.968 12.757 12.131 11.047 10.777 9.912 9.079 8.382 7.767 6.986 6.236 5.373 4.758 4.009 3.147 2.419 15.983 |
| 2 | heavy | 0.204 0.286 0.099 0.119 0.121 0.087 0.126 0.097 0.101 0.082 0.118 0.093 0.147 0.174 0.188 0.186 0.186 0.210 0.127 0.101 |
| 2 | loop | 16.288 15.449 14.427 14.050 13.401 12.543 11.575 11.056 10.512 9.696 9.152 8.282 7.176 6.661 5.758 5.294 4.449 3.637 3.025 2.322 |
| 3 | heavy | 0.223 0.146 0.125 0.100 0.159 0.137 0.128 0.107 0.086 0.089 0.094 0.156 0.113 0.121 0.208 0.129 0.120 0.122 0.152 0.147 |
| 3 | loop | 15.008 14.839 14.165 12.753 11.853 11.838 10.935 10.298 9.493 8.769 8.135 7.268 6.476 5.674 4.974 4.263 3.475 2.761 1.832 1.218 |

## Control: the same small programs without heavy.sh or a lock, 4 side by side, 52 s

1150 runs, median 0.11 s, max 3.47 s; `ps` alone took 6.6, 3.1 and 5.2 s during the freezes.

## CPU of a waiting caller, by kind of wait, after 4 s

lockf on a descriptor: 3.5 s, with or without `-t`. lockf on a file: 0.00 s. perl flock on a descriptor: 0.01 s.
