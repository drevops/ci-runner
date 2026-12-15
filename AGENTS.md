# AGENTS.md

This file provides guidance to AI agents when working with code in this repository.

## Project Overview

This is a Docker image project for a CI runner based on Debian `php:8.4-cli-trixie`. The image includes a suite of development tools for CI/CD pipelines, including PHP, Node.js, Docker, Composer and various testing utilities.

## Architecture

### Docker Image Structure

- **Multi-stage build**: Uses a `builder` stage to compile kcov from source, then copies binaries to the final image
- **containerd and runc overrides**: The upstream containerd and runc releases replace `containerd`, `containerd-shim-runc-v2`, `ctr` and `runc` from the Docker static bundle, so their security fixes arrive without waiting for a Docker release
- **Base image**: `php:8.4-cli-trixie`
- **Architectures**: The Dockerfile builds on both `linux/amd64` and `linux/arm64`. Binary download steps derive the architecture from `uname -m`, and kcov and PCOV compile natively per platform
- **Plugin location**: Docker CLI plugins (compose, buildx) are installed in `/usr/local/lib/docker/cli-plugins/`
- **Mock tools**: Some tools like `pygmy` and `sendmail` are symlinked to `/usr/bin/true` for framework compatibility

### Dependency Management

- **Renovate**: Automated dependency updates via `renovate.json`
- **Version annotations**: Each tool in the Dockerfile has a renovate comment with the datasource and version extraction pattern
- Example: `# renovate: datasource=github-releases depName=SimonKagstrom/kcov extractVersion=^(?<version>.*)$`

### Testing Infrastructure

- **Goss**: Environment testing using `goss.yaml` (defines expected commands, paths and behaviors)
- **dgoss**: Wrapper for running goss tests in Docker containers
- **Hadolint**: Dockerfile linting
- **Trivy**: Vulnerability scan of the built image. `.trivyignore.rego` skips findings published in the last 60 days, the fix window the project commits to. `.trivyignore.yaml` lists each accepted finding with its reason and an expiry date

## Common Commands

### Building

```bash
docker build -t drevops/ci-runner:test-ci .
```

### Testing Locally

```bash
# Install goss (if not already installed)
curl -fsSL https://goss.rocks/install | sh

# Build image
docker build -t drevops/ci-runner:test-ci .

# Run tests
dgoss run -i drevops/ci-runner:test-ci
```

On ARM64/Apple Silicon systems the image builds natively, so no emulation is needed. `GOSS_PATH` must point to the Linux arm64 goss binary that `dgoss` copies into the container. `CONTRIBUTING.md` lists the commands that download it.

```bash
export GOSS_PATH=~/bin/goss-linux-arm64
~/bin/dgoss run -i drevops/ci-runner:test-ci
```

### Linting

```bash
# Lint Dockerfile
docker run --rm -i hadolint/hadolint:v2.15.1@sha256:32dac94127fd60b7b7e3fbfc65e1383b9b5e25c9bfd7b8536de7a539fe68a12d < Dockerfile
```

### Version Information

```bash
# Extract package versions (outputs markdown format)
./versions.js "drevops/ci-runner:test-ci"

# Update README.md directly
./versions.js "drevops/ci-runner:test-ci" --update-readme README.md

# Update with custom section title
./versions.js "drevops/ci-runner:test-ci" --update-readme README.md --section "## Packages"
```

Tool configurations are defined in `versions-config.json`.

## Updating Dependencies

Dependencies are managed via Renovate bot with custom regex managers for Dockerfile annotations. To add a new tool:

1. Add installation RUN command in Dockerfile
2. Add renovate comment above it with datasource and depName
3. Add version check to goss.yaml
4. Add tool entry to `versions-config.json` with name, URL, version command and extraction regex

Example Dockerfile entry:

```dockerfile
# Install tool
# @see https://github.com/org/tool/releases
# renovate: datasource=github-releases depName=org/tool extractVersion=^(?<version>.*)$
# hadolint ignore=DL3003
RUN version=1.2.3 && \
    arch=$(uname -m) && \
    if [ "${arch}" = "x86_64" ]; then arch="amd64"; elif [ "${arch}" = "aarch64" ]; then arch="arm64"; fi && \
    asset="tool_linux_${arch}" && \
    mkdir -p /tmp/tool && \
    cd /tmp/tool && \
    curl -fsSL -o "${asset}" "https://github.com/org/tool/releases/download/v${version}/${asset}" && \
    curl -fsSL -o checksums.txt "https://github.com/org/tool/releases/download/v${version}/checksums.txt" && \
    sha256sum -c --ignore-missing checksums.txt && \
    install -m 0755 "${asset}" /usr/local/bin/tool && \
    cd / && \
    rm -rf /tmp/tool && \
    tool --version
```

When a tool ships per-architecture binaries, derive the architecture from `uname -m` and map it to the tool's naming scheme, as above. A hardcoded architecture breaks the build on the other platform.

Use `curl -f`, so an HTTP error fails the build. When the release publishes a SHA-256 checksum file, download it and run `sha256sum -c` before installing, as in the preceding example. `--ignore-missing` skips the other files that the checksum file lists. `sha256sum` still fails when the checksum file doesn't list the downloaded file.

Example `versions-config.json` entry:

```json
{
  "name": "Tool Name",
  "url": "https://tool-homepage.com",
  "cmd": "tool --version",
  "regex": "version[:\\s]+v?(\\d+\\.\\d+\\.\\d+)"
}
```

The regex is stored as a string and compiled with the `im` flags (case-insensitive, multiline).

## Dockerfile Formatting Rules

Multi-line RUN instructions must follow this format:

- Use `&&` at the end of each line (not at the beginning)
- First command begins on the same line as RUN
- Subsequent commands start on new lines, aligned with first command
- End each line (except last) with backslash `\`

Example:

```dockerfile
RUN apt-get update -qq && \
    apt-get install -y curl && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*
```

## GitHub Actions

Every workflow starts from `permissions: {}` and grants each job only the permissions it needs.

### Test Workflow (`.github/workflows/test.yml`)

Runs on pull requests and pushes to main as a matrix over amd64 (`ubuntu-latest`) and arm64 (`ubuntu-24.04-arm`) runners. Each leg builds the image natively for its architecture:

1. Dockerfile linting with hadolint
2. Image build
3. Goss tests via dgoss
4. Trivy scan that fails on a fixable MEDIUM or higher finding published more than 60 days ago. Set the `CI_TRIVY_IGNORE_FAILURE` repository variable to `1` to report findings without failing the job
5. Display package versions via `versions.js`

On pushes to main, the `push-canary-to-registry` job runs after both test jobs pass. It builds the image for `linux/amd64` and `linux/arm64` with QEMU and Buildx and pushes `canary` to both `drevops/ci-runner` on Docker Hub, using the `DOCKER_USER` and `DOCKER_PASS` secrets, and `ghcr.io/drevops/ci-runner` on GHCR, using `GITHUB_TOKEN`. The job uses the `canary` environment, which only `main` can deploy to, and reads the Docker Hub secrets from it.

### Release Docker Workflow (`.github/workflows/release-docker.yml`)

Runs on every pushed version tag, one run at a time. It checks that the tag is a version and that the tagged commit is on `main`. It then builds the image for `linux/amd64` and `linux/arm64` with provenance and an SBOM. 1 build pushes `<tag>` and `latest` to both `drevops/ci-runner` on Docker Hub and `ghcr.io/drevops/ci-runner` on GHCR, so both share 1 digest. It signs a build attestation for that digest in each registry. GHCR sign-in uses `GITHUB_TOKEN` through the job's `packages: write` permission. The job uses the `release` environment, which only version tags can deploy to and a reviewer must approve, and reads the Docker Hub secrets from it.

Both Docker Hub secrets live in the `release` and `canary` environments, with no repository copy:

- `DOCKER_USER` - Docker Hub username
- `DOCKER_PASS` - Docker Hub access token

Override the published Docker Hub image name (release and canary) by setting the `DOCKER_IMAGE` repository or organization variable; it defaults to `drevops/ci-runner`. The GHCR image name is `ghcr.io/<owner>/<repo>` in lowercase, because `GITHUB_TOKEN` can push only to packages of the repository owner.

### Draft Release Notes Workflow (`.github/workflows/draft-release-notes.yml`)

Keeps a draft GitHub release with notes for every pull request merged into main. With the `RELEASE_VERSION_SCHEME` repository variable set to `calver`, it names the draft after the next `YY.m.patch` version.

### Update README Workflow (`.github/workflows/update-readme.yml`)

Runs automatically after merges to main, or can be triggered manually:

1. Builds the Docker image
2. Runs `versions.js` with `--update-readme` flag to update README.md directly
3. Creates a pull request with the changes if README changed
4. Enables auto-merge on the pull request, so it merges once tests pass

The `versions.js` script:

- Reads tool configurations from `versions-config.json`
- Extracts versions from the Docker image
- Updates the "## Included packages" section in README.md
- Returns exit code 0 if no changes, 1 if changes were made

The workflow creates a pull request instead of pushing to main to respect branch protection rules. To trigger the test workflow on the created pull request, it needs a Personal Access Token (PAT) with `repo` scope in a secret named `PAT`. Without the PAT, it falls back to `GITHUB_TOKEN`, which doesn't trigger the test workflow.

The job uses the `readme` environment, so store `PAT` there and not as a repository secret. Give the environment a deployment branch rule that allows only `main`, then delete any repository copy of `PAT`. A job that uses an environment also reads repository secrets, and any branch's workflow can read a repository secret.

### Using the image in GitHub Actions

When using this image in GitHub Actions, include the `$HOME` fix:

```yaml
container:
  image: ghcr.io/drevops/ci-runner:26.12.1

steps:
  - name: Preserve $HOME set in the container
    run: echo HOME=/root >> "$GITHUB_ENV"  # https://github.com/actions/runner/issues/863
```

## Releasing

`RELEASING.md` describes how to release the project: the version format, where a release starts, what each release workflow publishes and the setup it needs. A release starts with a `YY.m.patch` tag pushed from a local clone. When asked to release a version, follow it. Update it in the same change as any release workflow.

Every job that publishes a release uses the `release` environment, which only version tags can deploy to and a reviewer must approve. Keep it that way in any new or changed release workflow.

## Security audit

`.github/workflows/audit.yml` runs OpenSSF Scorecard and CodeQL. The results appear under **Security > Code scanning** in the GitHub repository. `SECURITY.md` describes how to report a vulnerability and verify a published image.

## Updating from the template

This project was generated from a template and can pull the template's latest infrastructure (CI workflows, linting and test configuration, Docker, and docs) at any time. When you are asked to "update scaffold", fetch the updater skill from the template repository into the local `.claude/skills/` directory, then invoke it:

1. Create the target directory if it does not exist:

   ```bash
   mkdir -p .claude/skills/update-consumer-scaffold
   ```

2. Find the tag of the latest template release:

   ```bash
   gh release view --repo AlexSkrypnyk/scaffold --json tagName --jq .tagName
   ```

3. Download the skill of that release, with `TAG` replaced by the tag from step 2. A published release can't change, so the skill is the one that release shipped:

   ```bash
   curl -fsSL https://raw.githubusercontent.com/AlexSkrypnyk/scaffold/refs/tags/TAG/.scaffold/skills/update-consumer-scaffold/SKILL.md -o .claude/skills/update-consumer-scaffold/SKILL.md
   ```

4. Invoke the `update-consumer-scaffold` skill and follow its steps.

The skill directory is fetched on demand and is git-ignored - it is not committed to the project.

Restore these project-owned files after the template update: `Dockerfile`, `goss.yaml`, `versions.js`, `versions-config.json`, `logo.png`, `logo-dark.png`, `README.md`, `.github/workflows/test.yml` and `.github/workflows/update-readme.yml`. Merge the project's `packageRules` and `customManagers` back into `renovate.json`.

## Configure the GitHub repository

When you are asked to configure the project's GitHub repository (settings, labels or branch protection), run the following command in the project root:

```bash
curl -fsSL https://getscaffold.dev/install.sh | bash -s -- github
```

It needs GitHub CLI (`gh`) and a token in `SCAFFOLD_GITHUB_TOKEN`; it never uses the logged-in `gh` account. It leaves the project files untouched. Add `--dry-run` to print the changes without making them, and run with `--help` for the section options.
