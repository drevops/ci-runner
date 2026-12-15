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
RUN version=44 && \
    curl -fsSL -o "/tmp/kcov.tar.gz" "https://github.com/SimonKagstrom/kcov/archive/refs/tags/v${version}.tar.gz" && \
    mkdir -p /tmp/kcov && \
    tar -xz -C /tmp/kcov -f /tmp/kcov.tar.gz --strip 1 && \
    cd /tmp/kcov && \
    mkdir build && \
    cd build && \
    cmake -G 'Ninja' .. && \
    cmake --build . && \
    cmake --build . --target install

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
    curl -fsSL -o "/tmp/shellcheck-v${version}.tar.xz" "https://github.com/koalaman/shellcheck/releases/download/v${version}/shellcheck-v${version}.linux.${arch}.tar.xz" && \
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
    curl -fsSL -o "/tmp/shfmt-v${version}" "https://github.com/mvdan/sh/releases/download/v${version}/shfmt_v${version}_linux_${arch}" && \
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
    curl -fsSL -o "/usr/local/bin/codecov" "https://github.com/codecov/uploader/releases/download/v${version}/codecov-${asset}" && \
    chmod +x /usr/local/bin/codecov && \
    codecov --version

# Install Bats.
# @see https://github.com/bats-core/bats-core/releases
# renovate: datasource=github-releases depName=bats-core/bats-core extractVersion=^(?<version>.*)$
# hadolint ignore=DL3003
RUN version=1.14.0 && \
    curl -fsSL -o "/tmp/bats.tar.gz" "https://github.com/bats-core/bats-core/archive/v${version}.tar.gz" && \
    mkdir -p /tmp/bats && tar -xz -C /tmp/bats -f /tmp/bats.tar.gz --strip 1 && \
    cd /tmp/bats && \
    ./install.sh /usr/local && \
    rm -rf /tmp/bats* && \
    bats -v

# Install Docker.
# @see https://download.docker.com/linux/static/stable
# renovate: datasource=github-releases depName=moby/moby extractVersion=^docker-v(?<version>.*)$
RUN version=29.10.2 && \
    arch=$(uname -m) && \
    curl -fsSL -o "/tmp/docker-${version}.tgz" "https://download.docker.com/linux/static/stable/${arch}/docker-${version}.tgz" && \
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
# hadolint ignore=DL3003
RUN version=5.8.1 && \
    asset="docker-compose-linux-$(uname -m)" && \
    mkdir -p /tmp/compose /usr/local/lib/docker/cli-plugins && \
    cd /tmp/compose && \
    curl -fsSL -o "${asset}" "https://github.com/docker/compose/releases/download/v${version}/${asset}" && \
    curl -fsSL -o "${asset}.sha256" "https://github.com/docker/compose/releases/download/v${version}/${asset}.sha256" && \
    sha256sum -c "${asset}.sha256" && \
    install -m 0755 "${asset}" /usr/local/lib/docker/cli-plugins/docker-compose && \
    cd / && \
    rm -rf /tmp/compose && \
    docker compose version

# Install Docker buildx (docker buildx).
# @see https://github.com/docker/buildx/releases
# renovate: datasource=github-releases depName=docker/buildx extractVersion=^(?<version>.*)$
# hadolint ignore=DL3003
RUN version=0.39.1 && \
    arch=$(uname -m) && \
    if [ "${arch}" = "x86_64" ]; then arch="amd64"; elif [ "${arch}" = "aarch64" ]; then arch="arm64"; fi && \
    asset="buildx-v${version}.linux-${arch}" && \
    mkdir -p /tmp/buildx && \
    cd /tmp/buildx && \
    curl -fsSL -o "${asset}" "https://github.com/docker/buildx/releases/download/v${version}/${asset}" && \
    curl -fsSL -o checksums.txt "https://github.com/docker/buildx/releases/download/v${version}/checksums.txt" && \
    sha256sum -c --ignore-missing checksums.txt && \
    install -m 0755 "${asset}" /usr/local/lib/docker/cli-plugins/docker-buildx && \
    cd / && \
    rm -rf /tmp/buildx && \
    docker buildx version

# Install composer.
# @see https://getcomposer.org/download
# renovate: datasource=github-releases depName=composer/composer extractVersion=^(?<version>.*)$
ENV COMPOSER_ALLOW_SUPERUSER=1
# hadolint ignore=DL4006
RUN version=2.11.4 && \
    curl -fsS https://getcomposer.org/download/${version}/composer.phar.sha256sum | awk '{ print $1, "composer.phar" }' > composer.phar.sha256sum && \
    curl -fsS -o composer.phar https://getcomposer.org/download/${version}/composer.phar && \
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
# hadolint ignore=DL3003
RUN version=26.15.0 && \
    arch=$(uname -m) && \
    if [ "${arch}" = "x86_64" ]; then arch="x64"; elif [ "${arch}" = "aarch64" ]; then arch="arm64"; fi && \
    archive="node-v${version}-linux-${arch}.tar.xz" && \
    mkdir -p /tmp/node && \
    cd /tmp/node && \
    curl -fsSL -o "${archive}" "https://nodejs.org/download/release/v${version}/${archive}" && \
    curl -fsSL -o SHASUMS256.txt "https://nodejs.org/download/release/v${version}/SHASUMS256.txt" && \
    sha256sum -c --ignore-missing SHASUMS256.txt && \
    tar -xJ -C /usr/local --strip-components=1 -f "${archive}" && \
    cd / && \
    rm -rf /tmp/node && \
    node --version && \
    npm --version

# Install Yarn.
# @see https://www.npmjs.com/package/yarn
# renovate: datasource=npm depName=yarn extractVersion=^(?<version>.*)$
RUN version=1.22.22 && \
    curl -fsSL -o "/tmp/yarn-${version}.tgz" "https://registry.npmjs.org/yarn/-/yarn-${version}.tgz" && \
    mkdir -p /usr/local/lib/node_modules/yarn && \
    tar -xz -C /usr/local/lib/node_modules/yarn --strip-components=1 -f "/tmp/yarn-${version}.tgz" && \
    chmod +x /usr/local/lib/node_modules/yarn/bin/yarn.js && \
    ln -s ../lib/node_modules/yarn/bin/yarn.js /usr/local/bin/yarn && \
    ln -s ../lib/node_modules/yarn/bin/yarn.js /usr/local/bin/yarnpkg && \
    rm -rf "/tmp/yarn-${version}.tgz" && \
    yarn --version
