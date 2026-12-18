# syntax=docker/dockerfile:1
# Amazon Corretto, unpacked under /usr/lib/jvm and copied onto scratch, so
# the overlay lands on any base without touching the JDK the workload ships.
# /usr/lib/jvm is one of the places Gradle searches for toolchains, and each
# NVA build asks for one of these major versions.
FROM dhi.io/debian-base:trixie-dev AS build
ARG TARGETARCH
# A release and its checksums belong together: copy all three from the
# release notes at https://github.com/corretto/corretto-25/releases or
# https://github.com/corretto/corretto-21/releases, and update `provides`
# in nva.yaml.
ARG CORRETTO_25_VERSION=25.0.5.1.2
ARG CORRETTO_25_SHA256_AMD64=8d2be3f035dbdb7f7475e2f7009b7dc20683bfc351ad41064218c8de596c9644
ARG CORRETTO_25_SHA256_ARM64=9370d3e5bcf0d165e6be4a78c3f6b57160af16d3033319af583800251eb91df2
ARG CORRETTO_21_VERSION=21.0.13.1.2
ARG CORRETTO_21_SHA256_AMD64=2aaa2a9a43143b20ff0b28c8d0da27407b97dc40b160d9a2f60a26965815e948
ARG CORRETTO_21_SHA256_ARM64=55751c47c7e3be3b33af43ccdcf3a6f4814d308390b7400477594d421bd16a53
# Node, which Spotless needs to format Markdown with Prettier. The version and
# checksums are in SHASUMS256.txt at https://nodejs.org/dist/latest-v24.x/.
ARG NODE_VERSION=24.24.0
ARG NODE_SHA256_AMD64=e18f625c59096773a08eabc889e41a9b44a265478ca3ad36441b66f8216dde17
ARG NODE_SHA256_ARM64=1d72b6c0f94bed300f455af7a57c373b1b899cf6768c51176b336a200db5de31
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl xz-utils \
 && rm -rf /var/lib/apt/lists/*

# Corretto names its archives x64 and aarch64, not amd64 and arm64.
RUN set -eux; \
    install_corretto() { \
      version="$1"; sha256="$2"; \
      home="/out/usr/lib/jvm/amazon-corretto-${version%%.*}"; \
      archive="amazon-corretto-${version}-linux-${arch}.tar.gz"; \
      curl -fsSL -o "/tmp/$archive" \
        "https://corretto.aws/downloads/resources/${version}/$archive"; \
      echo "$sha256  /tmp/$archive" | sha256sum -c -; \
      mkdir -p "$home"; \
      tar -xzf "/tmp/$archive" -C "$home" --strip-components=1; \
      "$home/bin/java" -version 2>&1 | grep -q "Corretto-${version}"; \
    }; \
    case "$TARGETARCH" in \
      amd64) arch=x64; sha256_25="$CORRETTO_25_SHA256_AMD64"; sha256_21="$CORRETTO_21_SHA256_AMD64" ;; \
      arm64) arch=aarch64; sha256_25="$CORRETTO_25_SHA256_ARM64"; sha256_21="$CORRETTO_21_SHA256_ARM64" ;; \
      *) echo "unsupported TARGETARCH: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    install_corretto "$CORRETTO_25_VERSION" "$sha256_25"; \
    install_corretto "$CORRETTO_21_VERSION" "$sha256_21"

# Node names its archives x64 and arm64.
RUN set -eux; \
    case "$TARGETARCH" in \
      amd64) arch=x64; sha256="$NODE_SHA256_AMD64" ;; \
      arm64) arch=arm64; sha256="$NODE_SHA256_ARM64" ;; \
      *) echo "unsupported TARGETARCH: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    archive="node-v${NODE_VERSION}-linux-${arch}.tar.xz"; \
    curl -fsSL -o "/tmp/$archive" "https://nodejs.org/dist/v${NODE_VERSION}/$archive"; \
    echo "$sha256  /tmp/$archive" | sha256sum -c -; \
    mkdir -p /out/usr/local/lib/nodejs; \
    tar -xJf "/tmp/$archive" -C /out/usr/local/lib/nodejs --strip-components=1; \
    /out/usr/local/lib/nodejs/bin/node --version | grep -qx "v${NODE_VERSION}"

# A kit cannot add to PATH, so the newest JDK and Node are linked into a folder
# that is already there. JAVA_HOME comes from the `java_home` arg in nva.yaml.
RUN mkdir -p /out/usr/local/bin \
 && ln -s /usr/lib/jvm/amazon-corretto-25/bin/java /usr/lib/jvm/amazon-corretto-25/bin/javac \
      /usr/local/lib/nodejs/bin/node /usr/local/lib/nodejs/bin/npm /usr/local/lib/nodejs/bin/npx \
      /out/usr/local/bin/

# Hand the tree to root whatever uid packed the archive, as a root-run
# install would have left it.
RUN chown -R 0:0 /out

# The overlay: the JDKs, touching nothing under /home.
FROM scratch
COPY --from=build /out /
