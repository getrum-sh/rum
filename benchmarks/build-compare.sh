#!/usr/bin/env bash
# Compare clean container builds using the same pinned platform and base image.
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
RUNS=${RUNS:-3}
if [ -z "${PLATFORM:-}" ]; then
    engine_arch=$(docker info --format '{{.Architecture}}')
    case "$engine_arch" in
        x86_64) engine_arch=amd64 ;;
        aarch64) engine_arch=arm64 ;;
    esac
    PLATFORM="linux/$engine_arch"
fi
BASE_IMAGE=${BASE_IMAGE:-public.ecr.aws/amazonlinux/amazonlinux@sha256:3e7b0ffe7af430d7af252a12ecb419209afb008e3a3552fab7474ae3e513bbda}
BENCH_PACKAGE=${BENCH_PACKAGE:-jq}
BENCH_LOGDIR=${BENCH_LOGDIR:-$(mktemp -d)}
mkdir -p "$BENCH_LOGDIR"
if ! [[ "$RUNS" =~ ^[1-9][0-9]*$ ]]; then
    echo "RUNS must be a positive integer" >&2
    exit 2
fi
echo "Raw output: $BENCH_LOGDIR"
docker pull --platform "$PLATFORM" "$BASE_IMAGE"
docker version > "$BENCH_LOGDIR/docker-version.txt"
docker info --format '{{.OSType}}/{{.Architecture}} {{.NCPU}} vCPUs {{.MemTotal}} bytes RAM' > "$BENCH_LOGDIR/runner.txt"
docker image inspect --format '{{.Id}} {{.Os}}/{{.Architecture}}' "$BASE_IMAGE" > "$BENCH_LOGDIR/base-image.txt"
baseline_status=0
docker run --rm --network none --platform "$PLATFORM" --entrypoint rpm "$BASE_IMAGE" -q "$BENCH_PACKAGE" ||
    baseline_status=$?
if ((baseline_status != 1)); then
    echo "$BENCH_PACKAGE must be absent from a working base image (rpm exit: $baseline_status)" >&2
    exit 1
fi

raw="$BENCH_LOGDIR/builds.tsv"
printf 'run\tmanager\tseconds\n' > "$raw"
tag="rum-bench-$$"
trap 'docker image rm "$tag:dnf" "$tag:rum" >/dev/null 2>&1 || :' EXIT
for ((run = 1; run <= RUNS; run++)); do
    managers=(rum dnf)
    if ((run % 2 == 0)); then
        managers=(dnf rum)
    fi
    for manager in "${managers[@]}"; do
        log="$BENCH_LOGDIR/$run-$manager.build"
        start=$(python3 -c 'import time; print(time.monotonic())')
        if ! docker build --no-cache --platform "$PLATFORM" --build-arg "PACKAGE_MANAGER=$manager" \
            --build-arg "BASE_IMAGE=$BASE_IMAGE" --build-arg "BENCH_PACKAGE=$BENCH_PACKAGE" \
            -t "$tag:$manager" "$here" > "$log" 2>&1; then
            cat "$log" >&2
            exit 1
        fi
        elapsed=$(python3 -c 'import sys,time; print(f"{time.monotonic()-float(sys.argv[1]):.3f}")' "$start")
        docker run --rm --network none --platform "$PLATFORM" --entrypoint rpm "$tag:$manager" -q "$BENCH_PACKAGE"
        docker run --rm --network none --platform "$PLATFORM" --entrypoint rpm "$tag:$manager" \
            -qa --qf '%{NAME}\t%{EPOCHNUM}\t%{VERSION}\t%{RELEASE}\t%{ARCH}\n' |
            sort > "$BENCH_LOGDIR/$run-$manager.rpms"
        printf '%s\t%s\t%s\n' "$run" "$manager" "$elapsed" | tee -a "$raw"
    done
    diff -u "$BENCH_LOGDIR/$run-dnf.rpms" "$BENCH_LOGDIR/$run-rum.rpms"
done
