# syntax=docker/dockerfile:1
# Amazon Corretto, unpacked under /usr/lib/jvm and copied onto scratch, so
# the overlay lands on any base without touching the JDK the workload ships.
# /usr/lib/jvm is one of the places Gradle searches for toolchains, and the
# NVA builds ask for this vendor and major version by name.
FROM dhi.io/debian-base:trixie-dev AS build
ARG TARGETARCH
# The release and its checksums belong together: copy all three from the
# release notes at https://github.com/corretto/corretto-25/releases, and
# update `provides` in nva.yaml.
ARG CORRETTO_VERSION=25.0.5.1.2
ARG CORRETTO_SHA256_AMD64=8d2be3f035dbdb7f7475e2f7009b7dc20683bfc351ad41064218c8de596c9644
ARG CORRETTO_SHA256_ARM64=9370d3e5bcf0d165e6be4a78c3f6b57160af16d3033319af583800251eb91df2
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*

# Corretto names its archives x64 and aarch64, not amd64 and arm64.
RUN set -eux; \
    case "$TARGETARCH" in \
      amd64) arch=x64; sha256="$CORRETTO_SHA256_AMD64" ;; \
      arm64) arch=aarch64; sha256="$CORRETTO_SHA256_ARM64" ;; \
      *) echo "unsupported TARGETARCH: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    archive="amazon-corretto-${CORRETTO_VERSION}-linux-${arch}.tar.gz"; \
    curl -fsSL -o "/tmp/$archive" \
      "https://corretto.aws/downloads/resources/${CORRETTO_VERSION}/$archive"; \
    echo "$sha256  /tmp/$archive" | sha256sum -c -; \
    mkdir -p /out/usr/lib/jvm/amazon-corretto-25; \
    tar -xzf "/tmp/$archive" -C /out/usr/lib/jvm/amazon-corretto-25 --strip-components=1; \
    /out/usr/lib/jvm/amazon-corretto-25/bin/java -version 2>&1 | grep -q "Corretto-${CORRETTO_VERSION}"

# Hand the tree to root whatever uid packed the archive, as a root-run
# install would have left it.
RUN chown -R 0:0 /out

# The overlay: one JDK, touching nothing under /home.
FROM scratch
COPY --from=build /out /
