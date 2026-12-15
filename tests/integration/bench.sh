#!/usr/bin/env bash
# Metadata benchmark for a disposable RPM system. It clears both package caches.
# BENCH* lines are consumed by run-local.sh and the OS Matrix workflow.
set -euo pipefail
export LC_ALL=C

RUM=${RUM:-./target/release/rum}
DNF_BIN=${DNF_BIN:-dnf}
RUNS=${RUNS:-5}
BENCH_PACKAGE=${BENCH_PACKAGE:-jq}
BENCH_LOGDIR=${BENCH_LOGDIR:-$(mktemp -d)}
mkdir -p "$BENCH_LOGDIR"

if ! [[ "$RUNS" =~ ^[1-9][0-9]*$ ]]; then
    echo "RUNS must be a positive integer" >&2
    exit 2
fi

measure() {
    local label=$1
    shift
    local log="$BENCH_LOGDIR/$label"
    python3 - "$log" "$@" <<'PY' || return
import pathlib
import resource
import subprocess
import sys
import time

log = pathlib.Path(sys.argv[1])
with log.with_suffix(".stdout").open("w") as out, log.with_suffix(".stderr").open("w") as err:
    start = time.perf_counter()
    proc = subprocess.run(sys.argv[2:], stdout=out, stderr=err)
    elapsed = time.perf_counter() - start
    rss = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
if proc.returncode:
    print(f"{log.name}: {proc.args!r} exited {proc.returncode}; see {log}.stderr", file=sys.stderr)
    raise SystemExit(1)
print(f"{elapsed:.6f}\t{rss}")
PY
    if grep -Eiq 'error:|failed|ignoring repositor|skipped' "$log.stderr" ||
       grep -Eiq '^(error:|errors during downloading|failed to download|ignoring repositories)' "$log.stdout"; then
        echo "$label: repository or command diagnostic; see $log.stdout and $log.stderr" >&2
        return 1
    fi
}

repo_ids() {
    awk 'NR > 1 && NF { print $1 }' | sort -u
}

compare() {
    python3 - "$@" <<'PY'
import difflib
import pathlib
import sys

before, after = map(pathlib.Path, sys.argv[1:])
diff = list(difflib.unified_diff(
    before.read_text().splitlines(keepends=True),
    after.read_text().splitlines(keepends=True),
    fromfile=str(before),
    tofile=str(after),
))
if diff:
    sys.stderr.writelines(diff)
    raise SystemExit(1)
PY
}

package_rows() {
    awk -v package="$BENCH_PACKAGE" 'index($1, package ".") == 1 && NF >= 3 {
        version = $2
        sub(/^0:/, "", version)
        print $1, version, $3
    }' | sort -u
}

{
    printf 'kernel: '; uname -sm
    cat /etc/os-release
    rpm --version
    "$RUM" --version
    "$DNF_BIN" --version
    printf 'package: %s\n' "$BENCH_PACKAGE"
} > "$BENCH_LOGDIR/environment.txt"
cat "$BENCH_LOGDIR/environment.txt"
printf 'Raw output: %s\n' "$BENCH_LOGDIR"

"$RUM" repolist --enabled | repo_ids > "$BENCH_LOGDIR/rum.repos"
"$DNF_BIN" -q repolist --enabled | repo_ids > "$BENCH_LOGDIR/dnf.repos"
test -s "$BENCH_LOGDIR/rum.repos"
compare "$BENCH_LOGDIR/dnf.repos" "$BENCH_LOGDIR/rum.repos"

raw="$BENCH_LOGDIR/measurements.tsv"
printf 'run\tmanager\toperation\tseconds\tmax_rss_kib\n' > "$raw"
for ((run = 1; run <= RUNS; run++)); do
    managers=(dnf rum)
    if ((run % 2 == 0)); then
        managers=(rum dnf)
    fi
    for manager in "${managers[@]}"; do
        if [[ $manager == dnf ]]; then
            "$DNF_BIN" clean all
            cold=("$DNF_BIN" makecache)
            warm=("$DNF_BIN" -q --cacheonly list --available "$BENCH_PACKAGE")
        else
            "$RUM" clean all
            cold=("$RUM" makecache)
            warm=("$RUM" list available "$BENCH_PACKAGE")
        fi
        sample=$(measure "$run-$manager-cold" "${cold[@]}")
        printf '%s\t%s\tmakecache\t%s\n' "$run" "$manager" "$sample" >> "$raw"
        if [[ $manager == rum ]]; then
            awk '/ packages \(refreshed\)$/ { print $1 }' "$BENCH_LOGDIR/$run-rum-cold.stdout" |
                sort -u > "$BENCH_LOGDIR/$run-rum-refreshed.repos"
            compare "$BENCH_LOGDIR/rum.repos" "$BENCH_LOGDIR/$run-rum-refreshed.repos"
        fi
        sample=$(measure "$run-$manager-warm" "${warm[@]}")
        printf '%s\t%s\tlist-available\t%s\n' "$run" "$manager" "$sample" >> "$raw"
        package_rows < "$BENCH_LOGDIR/$run-$manager-warm.stdout" > "$BENCH_LOGDIR/$run-$manager.packages"
        test -s "$BENCH_LOGDIR/$run-$manager.packages"
    done
    compare "$BENCH_LOGDIR/$run-dnf.packages" "$BENCH_LOGDIR/$run-rum.packages"
done

python3 - "$raw" <<'PY'
import csv
import statistics
import sys

with open(sys.argv[1], newline="") as data:
    rows = list(csv.DictReader(data, delimiter="\t"))
for op in ("makecache", "list-available"):
    dnf, rum = (
        [r for r in rows if r["manager"] == manager and r["operation"] == op]
        for manager in ("dnf", "rum")
    )
    d, r = (statistics.median(float(row["seconds"]) for row in sample) for sample in (dnf, rum))
    dm, rm = (statistics.median(int(row["max_rss_kib"]) for row in sample) / 1024 for sample in (dnf, rum))
    print(f"BENCH {op} dnf={d:.3f} rum={r:.3f} speedup={d/r:.2f}x")
    print(f"BENCH_RSS {op} dnf={dm:.1f}MiB rum={rm:.1f}MiB ratio={dm/rm:.2f}x")
PY
