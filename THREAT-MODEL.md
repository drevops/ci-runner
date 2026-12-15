# Threat model: ci-runner
<!-- threat-model-format: 1 -->

## System
A Docker image for CI pipelines, built from `Dockerfile` on `php:8.4-cli-trixie` for `linux/amd64` and `linux/arm64`.
GitHub Actions builds and tests it, and publishes it to Docker Hub (`drevops/ci-runner`) and GHCR (`ghcr.io/drevops/ci-runner`).
Consumers pull the image and run their own CI jobs in it as `root`. The repository is public and maintained by DrevOps.
`goss.yaml`, `versions.js` and the workflows do not ship in the image; they test, describe and publish it.

## Principals
- P1 Fork contributor: anyone who opens a pull request from a fork. Controls: the `Dockerfile`, workflows, `goss.yaml`, `versions.js` and docs in their head branch. Trusted for: nothing.
- P2 Upstream publisher: the projects whose releases the image and workflows download (base image, tool release assets, Debian packages, pinned GitHub Actions). Controls: the bytes at each pinned URL, tag or digest. Trusted for: shipping the release they tagged (assumed).
- P3 Renovate: the Renovate GitHub app. Controls: version bumps in `Dockerfile` annotations, workflow action pins and `renovate.json`-managed files, merged automatically after `Test` passes. Trusted for: proposing updates only from configured datasources.
- P4 Collaborator with write access: can push branches in the repository and run workflows from them. Trusted for: opening pull requests; not for publishing images or reading registry credentials.
- P5 Maintainer (maintain or admin role): pushes version tags, approves the `release` environment and manages repository settings. Trusted for: releasing.

## Assets
- A1 Docker Hub credentials (`DOCKER_USER`, `DOCKER_PASS`): whoever holds them can push any image under `drevops/ci-runner`.
- A2 Published image tags (`<version>`, `latest`, `canary`) on both registries: consumers run them as `root`, often with the host Docker socket mounted.
- A3 Build attestations: consumers rely on them to prove an image came from `release-docker.yml` at a version tag.
- A4 Write-scoped `GITHUB_TOKEN` and the optional `PAT` secret: they can push branches and open or merge pull requests.

## Wanted
- W1 A workflow path where P1 or P4 reads A1 or A4, or pushes an image under the project's name. Where: S1, S2, S3. Why: it compromises every consumer (assumed).
- W2 A download in the `Dockerfile` or a workflow that runs code from an unpinned or unverified source, or that a change can redirect. Where: S4, S1. Why: it ships attacker code in A2 (assumed).
- W3 A change that lets a tag that isn't a version, or a commit not on `main`, publish a release or an attestation. Where: S2. Why: it breaks A3 (assumed).
- W4 Script injection from attacker-controlled event data (titles, branch names, refs) into a `run:` step. Where: S1, S3, S5. Why: it runs code with the job's token (assumed).

## Not wanted

## Validation
- V1 A finding names the principal, the event that triggers the workflow and the step that reads the secret or writes the artifact, with file and line.
- V2 A supply-chain finding names the download line in `Dockerfile` or the workflow and shows which pin, checksum or digest is missing.
- V3 Check image changes by building and testing locally: `docker build -t drevops/ci-runner:test-ci .` then `dgoss run -i drevops/ci-runner:test-ci`.

## Surfaces
### S1 Pull request and branch CI
- paths: `.github/workflows/test.yml`, `.github/workflows/assign-author.yml`, `goss.yaml`, `versions.js`, `versions-config.json`, `.trivyignore.rego`, `.trivyignore.yaml`
- reached by: P1, P3, P4
- input: the head branch's `Dockerfile`, workflow files, test config and scripts
- invariants:
  - I1 Every workflow starts from `permissions: {}` and grants each job only what it needs. Enforced: `.github/workflows/*.yml` top-level `permissions`.
  - I2 Every checkout sets `persist-credentials: false`. Enforced: `.github/workflows/*.yml` `actions/checkout` steps.
  - I3 The canary push runs only on `push` to `main`, after `test` passes, and reads A1 from the `canary` environment. Enforced: `.github/workflows/test.yml` `push-canary-to-registry` `if`, `needs`, `environment`.
  - I4 Author assignment skips fork pull requests. Enforced: `.github/workflows/assign-author.yml` job `if`.
  - I5 Every third-party action is pinned by commit SHA. Enforced: `.github/workflows/*.yml` `uses:` lines.
  - I15 The QEMU binfmt and BuildKit images that `setup-qemu-action` and `setup-buildx-action` run are pinned by digest. Enforced: `.github/workflows/*.yml` `image` and `driver-opts` inputs.
  - I16 The goss and dgoss downloads are checked against SHA-256 values pinned in the workflow. Enforced: `.github/workflows/test.yml` step `Install goss`.
- sinks: `docker build`, `docker login`, `docker/build-push-action` with `push: true`

### S2 Release publishing
- paths: `.github/workflows/release-docker.yml`, `.github/workflows/draft-release-notes.yml`, `.github/release-drafter.yml`
- reached by: P5, P4 (assumed: tag creation is limited to maintain and admin by a `tags` ruleset)
- input: the pushed tag name and the tagged commit
- invariants:
  - I6 The release job rejects a tag that isn't `N.N.N` with an optional suffix, and a commit that isn't an ancestor of the default branch. Enforced: `.github/workflows/release-docker.yml` step `Check release tag`.
  - I7 The release job uses the `release` environment, so it reads A1 only after the environment's deployment policy and reviewer allow it. Enforced: `.github/workflows/release-docker.yml` `environment: release`.
  - I8 1 build pushes every tag to both registries, and each registry gets an attestation for that digest. Enforced: `.github/workflows/release-docker.yml` steps `Build and push Docker image`, `Attest Docker Hub image`, `Attest GHCR image`.
  - I9 Release notes escape `[`, `@` and backticks in pull request titles. Enforced: `.github/release-drafter.yml` `change-title-escapes`.
- sinks: registry push, `actions/attest-build-provenance`, draft release creation

### S3 README automation
- paths: `.github/workflows/update-readme.yml`
- reached by: P3, P5 (runs on push to `main` and manual dispatch)
- input: the tool versions the built image prints
- invariants:
  - I10 The workflow writes only through a pull request on `feature/update-readme-versions`, which merges after required checks pass. Enforced: `.github/workflows/update-readme.yml` steps `Create Pull Request`, `Enable auto-merge`.
  - I17 The job reads the `PAT` secret from the `readme` environment. Enforced: `.github/workflows/update-readme.yml` `environment: readme`.
- sinks: branch push and auto-merge with A4

### S4 Image build inputs
- paths: `Dockerfile`, `renovate.json`
- reached by: P2, P3, P1
- input: the base image, release assets and package indexes the build downloads, and Renovate's version bumps
- invariants:
  - I11 The base image is pinned by digest. Enforced: `Dockerfile` `FROM` lines.
  - I12 Composer, containerd, runc, Docker Compose, buildx and Node.js downloads are checked against their published SHA-256 checksums, and every `curl` fails on an HTTP error. The checksum files come from the same release as each download, so they catch corrupt or truncated downloads, not a replaced release. Enforced: `Dockerfile` `sha256sum -c` in those `RUN` steps, `curl -f`.
  - I13 Renovate updates wait `minimumReleaseAge` before they open, and merge only after `Test` passes. Enforced: `renovate.json` `minimumReleaseAge`, `internalChecksFilter`.
- sinks: `curl` downloads installed into `/usr/local/bin` and `/usr/local/lib/docker/cli-plugins`

### S5 Repository governance
- paths: `.github/CODEOWNERS`, `.github/FUNDING.yml`, `.claude/settings.json`
- reached by: P4, P5
- input: ownership rules and agent permissions
- invariants:
  - I14 Changes under `.github/` request the code owner's review. Enforced: `.github/CODEOWNERS`.
- sinks: review requirements, agent command allowlist

## Global invariants
- G1 A1 lives only in the `release` and `canary` environments, with no repository copy (assumed: a repository setting). Enforced: `RELEASING.md` setup steps.
- G2 The `PAT` secret lives only in the `readme` environment, which only `main` can deploy to, with no repository copy (assumed: a repository setting). Enforced: `AGENTS.md` setup steps.
