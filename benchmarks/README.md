# RUM and DNF on Amazon Linux 2023

The question is how much time RUM saves in a build once you count getting it into the image. Metadata matters for jobs that repeatedly start with an empty cache. A warm lookup measures a different workload.

## Native ARM64

We ran three paired trials on December 15, 2026 in a native ARM64 Colima VM on Apple Silicon. The VM used macOS Virtualization.framework with four vCPUs and 8 GiB allocated RAM. The container used Amazon Linux 2023.12.20261204, stock DNF 4.14.0, and RUM v0.1.0.11. We ran the two benchmark suites sequentially against live mirrors.

| Operation | DNF median | RUM median | DNF peak RSS¹ | RUM peak RSS¹ |
| --- | ---: | ---: | ---: | ---: |
| Cold `makecache` | 12.042 s | 1.611 s | 624.2 MiB | 112.8 MiB |
| Warm `list available jq` | 0.917 s | 0.032 s | 140.8 MiB | 54.3 MiB |

¹ Median of the three per-process peak RSS readings. The enabled repo and the `jq` row matched in every trial. Cold refresh measures each tool’s default workflow, including additional metadata fetched by DNF on this image.

[Raw measurements](results/al2023-arm64-2026-12-15/metadata.tsv) · [Command output](results/al2023-arm64-2026-12-15/metadata.log) · [Versions](results/al2023-arm64-2026-12-15/environment.txt) · [Returned package](results/al2023-arm64-2026-12-15/jq-lookup.txt) · [Image reference](results/al2023-arm64-2026-12-15/image-reference.txt)

Across three paired clean Docker builds, RUM took a median of 5.28 s including setup. Stock DNF took 20.08 s. All six builds produced the same 108 installed RPMs.

[Build timings](results/al2023-arm64-2026-12-15/builds.tsv) · [Build output](results/al2023-arm64-2026-12-15/build.log) · [RPM manifest](results/al2023-arm64-2026-12-15/jq-build-manifest.tsv) · [Docker engine](results/al2023-arm64-2026-12-15/runner.txt) · [Docker versions](results/al2023-arm64-2026-12-15/docker-version.txt)

## Emulated x86_64

On December 15, 2026, we ran three paired metadata trials on the x86_64 Amazon Linux 2023.12.20261204 container with stock DNF 4.14.0 and RUM v0.1.0.11. The x86_64 Colima VM ran on an Apple Silicon Mac with four vCPUs and 7.75 GiB of memory. Those trials used x86 emulation and live mirrors, and shared the VM with other validation jobs.

| Operation | DNF median | RUM median | DNF peak RSS¹ | RUM peak RSS¹ |
| --- | ---: | ---: | ---: | ---: |
| Cold `makecache` | 166.26 s | 16.11 s | 623.9 MiB | 113.8 MiB |
| Warm `list available jq` | 11.49 s | 0.69 s | 141.5 MiB | 55.2 MiB |

¹ Median of the three per-process peak RSS readings for each tool. The enabled repo and the returned [`jq` row](results/al2023-2026-12-15/jq-lookup.txt) matched in every trial. Cold refresh compares each tool’s default workflow. DNF fetched additional metadata on this image.

[Raw measurements](results/al2023-2026-12-15/metadata.tsv) · [Command output](results/al2023-2026-12-15/metadata.log) · [Versions](results/al2023-2026-12-15/environment.txt)

Across three paired clean Docker builds, RUM took a median of 54.37 s including setup. DNF took a median of 238.93 s. Every build produced the same 108 installed RPMs, including `jq` and its `oniguruma` dependency.

[Build timings](results/al2023-2026-12-15/builds.tsv) · [Build output](results/al2023-2026-12-15/build.log) · [RPM manifest](results/al2023-2026-12-15/jq-build-manifest.tsv) · [Base image](results/al2023-2026-12-15/base-image.txt) · [Docker versions](results/al2023-2026-12-15/docker-version.txt)

## Reproduce the clean build

Use a native ARM64 or x86_64 Docker engine, Bash, and Python 3. This downloads the pinned Amazon Linux 2023 base image, then alternates no-cache builds of a single Dockerfile with one package manager per build. Both install `jq`. The RUM build also downloads the pinned RUM release and installer. Each run checks that `jq` exists and compares every installed RPM's name, epoch, version, release, and architecture before accepting a result.

```sh
BENCH_LOGDIR=/tmp/rum-build-results bash benchmarks/build-compare.sh
```

The script uses the selected Docker engine’s architecture by default. Set `PLATFORM=linux/arm64` or `PLATFORM=linux/amd64` explicitly when needed. On Apple Silicon with multiple Docker contexts, set `DOCKER_CONTEXT` to the native ARM64 engine for the run. The script records individual wall-clock samples, Docker and image information, per-build logs, and complete RPM manifests. Pulling the base image and verifying the package set occur outside the timed build. The builds use the distribution's live mirrors. Run on a representative CI runner, with other builds idle, before using these results to estimate savings.

## Reproduce cold refreshes and warm lookups

Use a disposable RPM Linux container or VM with Python 3, a release binary, and DNF. The script clears both tools' caches. It compares enabled repo IDs and the resulting `jq` name, version, architecture, and repo on every iteration. A repository failure, empty lookup, or different result invalidates the run. The measured refresh is each manager's default policy for the same enabled repositories. DNF may download additional metadata.

```sh
BENCH_LOGDIR=/tmp/rum-metadata-results RUM=/usr/local/bin/rum \
  bash tests/integration/bench.sh
```

Set `DNF_BIN=dnf5` on a DNF5 environment to compare against that version. The timer records elapsed seconds and peak RSS as reported by Linux for the subprocess. `RUNS` changes the number of samples. The base-image-by-digest comparison above uses DNF4, which ships in Amazon Linux 2023.

## Try your build

Set `BENCH_PACKAGE` to a package your Amazon Linux 2023 build installs and run the comparison on your CI runner. Share the base image, tool versions, build timings, and any differences in the RPM manifests in a [GitHub issue](https://github.com/getrum-sh/rum/issues).
