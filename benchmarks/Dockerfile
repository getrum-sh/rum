ARG BASE_IMAGE=public.ecr.aws/amazonlinux/amazonlinux:2023
FROM ${BASE_IMAGE}
ARG BENCH_PACKAGE=jq
ARG PACKAGE_MANAGER=dnf
ARG RUM_VERSION=v0.1.0.11
RUN case "$PACKAGE_MANAGER" in \
      dnf) dnf -y install "$BENCH_PACKAGE" ;; \
      rum) curl -fsSLo /tmp/rum-install.sh https://raw.githubusercontent.com/getrum-sh/rum/a7a6d8f451b06fc292af126d1424492c21aa1b23/scripts/install.sh \
           && RUM_VERSION="$RUM_VERSION" sh /tmp/rum-install.sh \
           && rm /tmp/rum-install.sh \
           && rum -y install "$BENCH_PACKAGE" ;; \
      *) exit 2 ;; \
    esac
