FROM php:8.4-cli-trixie@sha256:150f2510d8d74a01a9dffa2fcaf1ec59050b9b8d6cf5c29ffa32b668f4fa0f01 AS builder

# hadolint ignore=DL3008
RUN apt-get update -qq && \
    apt-get install -y --no-install-recommends \
      binutils-dev \
      build-essential \
      cmake \
      curl \
      git \
      libcurl4-openssl-dev \
      libdw-dev \
      libiberty-dev \
      libssl-dev \
      ninja-build \
      python3 \
      zlib1g-dev

# Install kcov.
# @see https://github.com/SimonKagstrom/kcov/releases
# renovate: datasource=github-releases depName=SimonKagstrom/kcov extractVersion=^(?<version>.*)$
# hadolint ignore=DL3003
RUN version=43 && \
    curl -L -o "/tmp/kcov.tar.gz" "https://github.com/SimonKagstrom/kcov/archive/refs/tags/v${version}.tar.gz" && \
    mkdir -p /tmp/kcov && \
    tar -xz -C /tmp/kcov -f /tmp/kcov.tar.gz --strip 1 && \
    cd /tmp/kcov && \
    mkdir build && \
    cd build && \
    cmake -G 'Ninja' .. && \
    cmake --build . && \
    cmake --build . --target install

# Build Docker buildx from source, so its vulnerable Go modules can be updated
# before upstream releases them. The stage runs on the build platform and
# cross-compiles, so multi-platform builds do not emulate the Go compiler.
FROM --platform=$BUILDPLATFORM golang:1.27.4-trixie@sha256:0265811751813d84b20ece57dc7af6c2f9832595c5e8dc3d138f05aca9f9bf28 AS buildx-builder

ARG TARGETARCH

# @see https://github.com/docker/buildx/releases
# renovate: datasource=github-releases depName=docker/buildx extractVersion=^(?<version>.*)$
ARG buildx_version=0.39.1

# @see https://github.com/moby/go-archive/releases
# renovate: datasource=go depName=github.com/moby/go-archive extractVersion=^v(?<version>.*)$
ARG go_archive_version=0.3.3

WORKDIR /src/buildx

RUN curl -fsSL -o /tmp/buildx.tar.gz "https://github.com/docker/buildx/archive/refs/tags/v${buildx_version}.tar.gz" && \
    tar -xz -f /tmp/buildx.tar.gz --strip-components=1 && \
    go get "github.com/moby/go-archive@v${go_archive_version}" && \
    CGO_ENABLED=0 GOOS=linux GOARCH="${TARGETARCH}" go build -mod=mod -trimpath -ldflags "-s -w -X github.com/docker/buildx/version.Version=v${buildx_version} -X github.com/docker/buildx/version.Package=github.com/docker/buildx" -o /out/docker-buildx ./cmd/buildx

FROM php:8.4-cli-trixie@sha256:150f2510d8d74a01a9dffa2fcaf1ec59050b9b8d6cf5c29ffa32b668f4fa0f01

LABEL org.opencontainers.image.authors="Alex Skrypnyk <alex@drevops.com>" \
      org.opencontainers.image.description="CI runner with PHP, Node.js, Docker, and development tools" \
      org.opencontainers.image.source="https://github.com/drevops/ci-runner" \
      org.opencontainers.image.vendor="DrevOps" \
      maintainer="Alex Skrypnyk <alex@drevops.com>"

# Ensure temporary files are not retained in the image.
VOLUME /tmp

COPY --from=builder /usr/local/bin/kcov* /usr/local/bin/
COPY --from=builder /usr/local/share/doc/kcov /usr/local/share/doc/kcov

# Some frameworks may require presence of tools that are not required in CI container.
RUN ln -s /usr/bin/true /usr/local/bin/pygmy && \
    ln -s /usr/bin/true /usr/local/bin/sendmail

# Upgrade all installed packages and clean up.
# hadolint ignore=DL3005
RUN apt-get update -qq && \
    apt-get upgrade -y && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# hadolint ignore=DL3008
RUN apt-get update -qq && \
    apt-get install -y --no-install-recommends \
      aspell-en \
      binutils \
      curl \
      git \
      gnupg \
      jq \
      libcurl4t64 \
      libdw1t64 \
      lsof \
      lynx \
      openssh-client \
      procps \
      rsync \
      tree \
      unzip \
      vim \
      zip && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    mkdir -p "$HOME/.gnupg"

# Install shellcheck
# @see https://github.com/koalaman/shellcheck/releases
# renovate: datasource=github-releases depName=koalaman/shellcheck extractVersion=^(?<version>.*)$
RUN version=0.12.0 && \
    arch=$(uname -m) && \
    curl -L -o "/tmp/shellcheck-v${version}.tar.xz" "https://github.com/koalaman/shellcheck/releases/download/v${version}/shellcheck-v${version}.linux.${arch}.tar.xz" && \
    tar --xz -xvf "/tmp/shellcheck-v${version}.tar.xz" && \
    mv "shellcheck-v${version}/shellcheck" /usr/local/bin/ && \
    rm -rf "/tmp/shellcheck-v${version}.tar.xz" "shellcheck-v${version}" && \
    shellcheck --version

# Install shfmt
# @see https://github.com/mvdan/sh/releases
# renovate: datasource=github-releases depName=mvdan/sh extractVersion=^(?<version>.*)$
# hadolint ignore=SC2015
RUN version=3.15.0 && \
    arch=$(uname -m) && \
    if [ "${arch}" = "x86_64" ]; then arch="amd64"; elif [ "${arch}" = "aarch64" ]; then arch="arm64"; fi && \
    curl -L -o "/tmp/shfmt-v${version}" "https://github.com/mvdan/sh/releases/download/v${version}/shfmt_v${version}_linux_${arch}" && \
    mv "/tmp/shfmt-v${version}" /usr/local/bin/shfmt && \
    chmod +x /usr/local/bin/shfmt && \
    shfmt --version || true

# Install PCOV
# @see https://pecl.php.net/package/pcov
# renovate: datasource=github-releases depName=krakjoe/pcov extractVersion=^(?<version>.*)$
RUN version=1.0.12 && \
    pecl install "pcov-${version}" && \
    docker-php-ext-enable pcov && \
    rm -rf /tmp/pear && \
    php -m

# Install Codecov reporter.
# @see https://github.com/codecov/uploader/releases
# renovate: datasource=github-releases depName=codecov/uploader extractVersion=^(?<version>.*)$
RUN version=0.8.0 && \
    arch=$(uname -m) && \
    if [ "${arch}" = "x86_64" ]; then asset="linux"; else asset="${arch}"; fi && \
    curl -L -o "/usr/local/bin/codecov" "https://github.com/codecov/uploader/releases/download/v${version}/codecov-${asset}" && \
    chmod +x /usr/local/bin/codecov && \
    codecov --version

# Install Bats.
# @see https://github.com/bats-core/bats-core/releases
# renovate: datasource=github-releases depName=bats-core/bats-core extractVersion=^(?<version>.*)$
# hadolint ignore=DL3003
RUN version=1.14.0 && \
    curl -L -o "/tmp/bats.tar.gz" "https://github.com/bats-core/bats-core/archive/v${version}.tar.gz" && \
    mkdir -p /tmp/bats && tar -xz -C /tmp/bats -f /tmp/bats.tar.gz --strip 1 && \
    cd /tmp/bats && \
    ./install.sh /usr/local && \
    rm -rf /tmp/bats* && \
    bats -v

# Install Docker.
# @see https://download.docker.com/linux/static/stable
# renovate: datasource=github-releases depName=moby/moby extractVersion=^docker-v(?<version>.*)$
RUN version=29.10.1 && \
    arch=$(uname -m) && \
    curl -L -o "/tmp/docker-${version}.tgz" "https://download.docker.com/linux/static/stable/${arch}/docker-${version}.tgz" && \
    tar -xz -C /tmp -f "/tmp/docker-${version}.tgz" && \
    mv /tmp/docker/* /usr/bin && \
    rm -rf /tmp/docker* && \
    docker --version

# Install containerd over the copy in the Docker static bundle, which can lag
# behind containerd releases that carry security fixes.
# @see https://github.com/containerd/containerd/releases
# renovate: datasource=github-releases depName=containerd/containerd extractVersion=^(?<version>.*)$
# hadolint ignore=DL3003
RUN version=2.4.3 && \
    arch=$(uname -m) && \
    if [ "${arch}" = "x86_64" ]; then arch="amd64"; elif [ "${arch}" = "aarch64" ]; then arch="arm64"; fi && \
    archive="containerd-static-${version}-linux-${arch}.tar.gz" && \
    mkdir -p /tmp/containerd && \
    cd /tmp/containerd && \
    curl -fsSL -o "${archive}" "https://github.com/containerd/containerd/releases/download/v${version}/${archive}" && \
    curl -fsSL -o "${archive}.sha256sum" "https://github.com/containerd/containerd/releases/download/v${version}/${archive}.sha256sum" && \
    sha256sum -c "${archive}.sha256sum" && \
    tar -xz -f "${archive}" && \
    install -m 0755 bin/containerd bin/containerd-shim-runc-v2 bin/ctr /usr/bin/ && \
    cd / && \
    rm -rf /tmp/containerd && \
    containerd --version

# Install runc over the copy in the Docker static bundle, which can lag behind
# runc releases that carry security fixes.
# @see https://github.com/opencontainers/runc/releases
# renovate: datasource=github-releases depName=opencontainers/runc extractVersion=^(?<version>.*)$
# hadolint ignore=DL3003
RUN version=1.6.0 && \
    arch=$(uname -m) && \
    if [ "${arch}" = "x86_64" ]; then arch="amd64"; elif [ "${arch}" = "aarch64" ]; then arch="arm64"; fi && \
    mkdir -p /tmp/runc && \
    cd /tmp/runc && \
    curl -fsSL -o "runc.${arch}" "https://github.com/opencontainers/runc/releases/download/v${version}/runc.${arch}" && \
    curl -fsSL -o runc.sha256sum "https://github.com/opencontainers/runc/releases/download/v${version}/runc.sha256sum" && \
    sha256sum -c --ignore-missing runc.sha256sum && \
    install -m 0755 "runc.${arch}" /usr/bin/runc && \
    cd / && \
    rm -rf /tmp/runc && \
    runc --version

# Install Docker Compose V5 (docker compose).
# @see https://github.com/docker/compose/releases
# renovate: datasource=github-releases depName=docker/compose extractVersion=^(?<version>.*)$
RUN version=5.8.1 && \
    mkdir -p "/usr/local/lib/docker/cli-plugins" && \
    curl -sSL "https://github.com/docker/compose/releases/download/v${version}/docker-compose-$(uname -s)-$(uname -m)" -o "/usr/local/lib/docker/cli-plugins/docker-compose" && \
    chmod +x "/usr/local/lib/docker/cli-plugins/docker-compose" && \
    docker compose version

# Install Docker buildx (docker buildx) built in the buildx-builder stage.
COPY --from=buildx-builder /out/docker-buildx /usr/local/lib/docker/cli-plugins/docker-buildx
RUN docker buildx version

# Install composer.
# @see https://getcomposer.org/download
# renovate: datasource=github-releases depName=composer/composer extractVersion=^(?<version>.*)$
ENV COMPOSER_ALLOW_SUPERUSER=1
# hadolint ignore=DL4006
RUN version=2.11.3 && \
    curl -sS https://getcomposer.org/download/${version}/composer.phar.sha256sum | awk '{ print $1, "composer.phar" }' > composer.phar.sha256sum && \
    curl -sS -o composer.phar https://getcomposer.org/download/${version}/composer.phar && \
    sha256sum -c composer.phar.sha256sum && \
    chmod +x composer.phar && \
    mv composer.phar /usr/local/bin/composer && \
    rm composer.phar.sha256sum && \
    composer --version && \
    composer clear-cache
ENV PATH=/root/.composer/vendor/bin:$PATH

# Install NodeJS.
# @see https://nodejs.org/download/release/
# renovate: datasource=node depName=node versioning=node extractVersion=^v(?<version>.*)$
RUN version=26.14.0 && \
    arch=$(uname -m) && \
    if [ "${arch}" = "x86_64" ]; then arch="x64"; elif [ "${arch}" = "aarch64" ]; then arch="arm64"; fi && \
    curl -L -o "/tmp/node-${version}-linux-${arch}.tar.xz" "https://nodejs.org/download/release/v${version}/node-v${version}-linux-${arch}.tar.xz" && \
    tar -xJ -C /usr/local --strip-components=1 -f "/tmp/node-${version}-linux-${arch}.tar.xz" && \
    rm -rf "/tmp/node-${version}-linux-${arch}.tar.xz" && \
    node --version && \
    npm --version

# Install Yarn.
# @see https://www.npmjs.com/package/yarn
# renovate: datasource=npm depName=yarn extractVersion=^(?<version>.*)$
RUN version=1.22.22 && \
    curl -L -o "/tmp/yarn-${version}.tgz" "https://registry.npmjs.org/yarn/-/yarn-${version}.tgz" && \
    mkdir -p /usr/local/lib/node_modules/yarn && \
    tar -xz -C /usr/local/lib/node_modules/yarn --strip-components=1 -f "/tmp/yarn-${version}.tgz" && \
    chmod +x /usr/local/lib/node_modules/yarn/bin/yarn.js && \
    ln -s ../lib/node_modules/yarn/bin/yarn.js /usr/local/bin/yarn && \
    ln -s ../lib/node_modules/yarn/bin/yarn.js /usr/local/bin/yarnpkg && \
    rm -rf "/tmp/yarn-${version}.tgz" && \
    yarn --version
