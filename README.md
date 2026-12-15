<div align="center">
  <a href="https://getrum.sh/"><img src="assets/logo.svg" alt="RUM logo" width="96" height="96"></a>
</div>

# RUM — RPM package manager for Amazon Linux 2023

RUM is an experimental RPM package manager written in Rust. If DNF metadata refreshes and package lookups are a slow step in your Amazon Linux 2023 CI jobs or container builds, try RUM alongside DNF. RUM reads the same repository configuration and installed package database, and keeps its own metadata cache.

[Try in a container](#try-in-a-container) · [Reproduce the benchmarks](benchmarks/README.md) · [Release downloads](https://github.com/getrum-sh/rum/releases) · [Project site](https://getrum.sh/)

## Try in a container

Start a disposable Amazon Linux 2023 container with Docker or Podman.

```sh
docker run --rm -it public.ecr.aws/amazonlinux/amazonlinux:2023 bash
```

Inside the container, download the installer and try the release with the image's existing repositories.

```sh
curl -fsSLo /tmp/rum-install.sh https://getrum.sh/install.sh
RUM_VERSION=v0.1.0.11 sh /tmp/rum-install.sh
rum makecache
rum search jq
rum list installed bash
```

`makecache` writes a local metadata cache. The search and listing leave installed packages alone. The container and its cache are discarded when you exit.

For an existing Linux host where you want an unprivileged install, set `RUM_BINDIR` on the installer process.

```sh
mkdir -p "$HOME/.local/bin"
curl -fsSLo /tmp/rum-install.sh https://getrum.sh/install.sh
RUM_VERSION=v0.1.0.11 RUM_BINDIR="$HOME/.local/bin" sh /tmp/rum-install.sh
"$HOME/.local/bin/rum" --version
```

You can also download the versioned assets and their SHA-256 files directly. For example, on x86_64 Amazon Linux 2023.

```sh
release=https://github.com/getrum-sh/rum/releases/download/v0.1.0.11
asset=rum-0.1.0-x86_64-el9
mkdir -p "$HOME/.local/bin"
curl -fsSLO "$release/$asset"
curl -fsSLO "$release/$asset.sha256"
sha256sum -c "$asset.sha256"
install -m 0755 "$asset" "$HOME/.local/bin/rum"
```

## Benchmarks

In three paired `jq` Docker builds on a native ARM64 Amazon Linux 2023 VM, RUM took a median of **5.28 s** including setup. Stock DNF 4.14 took **20.08 s**. All six builds produced the same 108 installed RPMs. [Benchmark guide and raw results](benchmarks/README.md)

## Compatibility and scope

| Platform | Evidence |
| --- | --- |
| Amazon Linux 2023 | Primary trial environment. Release builds use the EL9 RPM ABI. |
| AlmaLinux 9 and 10, Oracle Linux 8 and 9 | [OS matrix](https://github.com/getrum-sh/rum/actions/workflows/os-matrix.yml) builds and tests both architectures. Check individual jobs for integration results. |
| Rocky Linux 9 | [CI](https://github.com/getrum-sh/rum/actions/workflows/ci.yml) defines RPM coexistence and dependency-resolution tests. |

GitHub Releases contains x86_64 and aarch64 builds for EL8, EL9, and EL10. The binary dynamically links to the system `librpm`. The release build label describes the RPM ABI and is one factor in compatibility.

RUM supports common query commands such as `repolist`, `makecache`, `search`, `info`, `provides`, and `list`. Transactions such as `install`, `upgrade`, and `remove` are experimental. Keep DNF available for system updates, DNF plugins, and repositories that require signed metadata. RUM has its own transaction history. RPM scriptlets may have persistent side effects when a transaction fails. See the [security policy](SECURITY.md) for the current verification behavior.

The warm query path maps parsed RPM repository metadata from a binary cache. The command-line tool, repository configuration, metadata, solver, and RPM integration live in separate [Rust crates](crates/). The [coexistence test](tests/integration/coexistence.sh) exercises RUM against the same installed package database as DNF.

## Build and test

On an RPM-based Linux host, install a Rust toolchain, a C compiler, and the `rpm-devel` package. Then build and test the workspace.

```sh
cargo build --locked --release --bin rum
cargo test --locked --workspace
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for details. If you try RUM in a CI or container build, open an [issue](https://github.com/getrum-sh/rum/issues) with the base image, DNF version, commands, and package results.

## License

[Apache-2.0](LICENSE).
