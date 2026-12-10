<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="logo-dark.png">
    <img width="400" src="logo.png" alt="ci-runner">
  </picture>
</p>

<h1 align="center">Docker image for CI runner</h1>

<div align="center">

[![Test](https://github.com/drevops/ci-runner/actions/workflows/test.yml/badge.svg)](https://github.com/drevops/ci-runner/actions/workflows/test.yml)
[![GitHub Issues](https://img.shields.io/github/issues/DrevOps/ci-runner.svg)](https://github.com/DrevOps/ci-runner/issues)
[![GitHub Pull Requests](https://img.shields.io/github/issues-pr/DrevOps/ci-runner.svg)](https://github.com/DrevOps/ci-runner/pulls)
![GitHub release (latest by date)](https://img.shields.io/github/v/release/drevops/ci-runner)
![LICENSE](https://img.shields.io/github/license/drevops/ci-runner)
![Renovate](https://img.shields.io/badge/renovate-enabled-green?logo=renovatebot)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/drevops/ci-runner/badge)](https://scorecard.dev/viewer/?uri=github.com/drevops/ci-runner)
[![OpenSSF Best Practices](https://www.bestpractices.dev/projects/17536/badge)](https://www.bestpractices.dev/projects/17536)

[![Docker Pulls](https://img.shields.io/docker/pulls/drevops/ci-runner?logo=docker)](https://hub.docker.com/r/drevops/ci-runner)
![amd64](https://img.shields.io/badge/arch-linux%2Famd64-brightgreen)
![arm64](https://img.shields.io/badge/arch-linux%2Farm64-brightgreen)

[![Vortex Ecosystem](https://img.shields.io/badge/%F0%9F%8C%80-Vortex%20Ecosystem-2C5A68?style=for-the-badge&labelColor=65ACBC)](https://github.com/drevops/vortex)
</div>

---

Based on Debian `php:8.4-cli-trixie`.

## Included packages

- [aspell](http://aspell.net): `3.1.20`
- [Bats](https://github.com/bats-core/bats-core): `1.14.0`
- [Composer](https://getcomposer.org): `2.11.3`
- [Codecov](https://codecov.io): `0.8.0`
- [containerd](https://github.com/containerd/containerd): `2.4.3`
- [curl](https://curl.se): `8.14.1`
- [Docker](https://www.docker.com): `29.10.1`
- [Docker Buildx](https://github.com/docker/buildx): `0.39.1`
- [Docker Compose](https://docs.docker.com/compose): `5.8.1`
- [Git](https://git-scm.com): `2.47.3`
- [GnuPG](https://gnupg.org): `2.4.7`
- [jq](https://jqlang.github.io/jq): `1.7`
- [kcov](https://github.com/SimonKagstrom/kcov): `43`
- [lsof](https://github.com/lsof-org/lsof): `4.99.4`
- [Lynx](https://lynx.invisible-island.net): `2.9.2`
- [Node.js](https://nodejs.org): `26.14.0`
- [npm](https://www.npmjs.com): `11.21.3`
- [npx](https://www.npmjs.com/package/npx): `11.21.3`
- [PHP](https://www.php.net): `8.4.28`
- [rsync](https://rsync.samba.org): `3.5.0`
- [runc](https://github.com/opencontainers/runc): `1.6.0`
- [ShellCheck](https://www.shellcheck.net): `0.12.0`
- [shfmt](https://github.com/mvdan/sh): `3.15.0`
- [OpenSSH](https://www.openssh.com): `10.0`
- [tree](http://mama.indstate.edu/users/ice/tree): `2.2.1`
- [UnZip](http://www.info-zip.org/UnZip.html): `6.00`
- [Vim](https://www.vim.org): `9.1`
- [Yarn](https://yarnpkg.com): `1.22.22`
- [Zip](http://www.info-zip.org/Zip.html): `3.0`

## Usage

Make sure to **always** pin the version of [this image](https://hub.docker.com/r/drevops/ci-runner) to the tag:

```text
drevops/ci-runner:25.8.0
```

[GitHub Container Registry](https://github.com/drevops/ci-runner/pkgs/container/ci-runner) carries the same tags as Docker Hub, with the same digests, for every release after `26.12.0`:

```text
ghcr.io/drevops/ci-runner:26.12.1
```

For testing purposes, you can use the `canary` tag from either registry:

```text
drevops/ci-runner:canary
ghcr.io/drevops/ci-runner:canary
```

In GitHub Actions, pull the image from GitHub Container Registry. Pulls from GitHub-hosted runners stay on GitHub's network and skip the Docker Hub rate limit. Add a fix for the overwritten `$HOME`:

```yaml
name: Test

jobs:
  test:
    runs-on: ubuntu-latest

    container:
      image: ghcr.io/drevops/ci-runner:26.12.1

    steps:
      - name: Preserve $HOME set in the container
        run: echo HOME=/root >> "$GITHUB_ENV" # https://github.com/actions/runner/issues/863

      - name: Check out the repo
        uses: actions/checkout@v5
```

## Contribute

[`CONTRIBUTING.md`](CONTRIBUTING.md) lists the commands that build the image and run the linters and tests. [`RELEASING.md`](RELEASING.md) lists the steps to release a version.

## Security

To report a vulnerability privately, follow [`SECURITY.md`](SECURITY.md). It also lists the versions that get security fixes and shows how to verify an image.

Jobs in the image run as `root`. The image includes the Docker CLI, so a job that mounts the host's Docker socket controls the host's Docker daemon. Mount the socket only for jobs that run code you trust.

The base image is pinned by digest. Debian packages install from the Debian repositories at their latest version when the image is built. Every other tool installs at a fixed version from its upstream release over HTTPS, and the build checks Composer against its published SHA-256 checksum. Renovate collects new versions into 1 pull request after each has been out for 7 days, and that pull request merges only after the `Test` workflow passes.

## Configure the GitHub repository

To apply the Scaffold repository settings, labels, security settings and rulesets to this project's GitHub repository, run the following command in the project's root directory:

```bash
curl -fsSL https://getscaffold.dev/install.sh | bash -s -- github
```

The command needs [GitHub CLI](https://cli.github.com) and a GitHub token in `SCAFFOLD_GITHUB_TOKEN`. The [GitHub repository setup](https://getscaffold.dev/github) page lists the permissions the token needs.

After the repository is configured, follow [Harden your project](https://getscaffold.dev/harden) for the security steps that only the project's owner can take, such as earning the OpenSSF Best Practices badge.

---
_This repository was created using the [Scaffold](https://getscaffold.dev/) project template_
