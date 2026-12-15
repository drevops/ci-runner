# Releasing

Follow this guide to release a new version of this project. It's for maintainers with write access to the repository. It covers what a release publishes, the setup each release workflow needs and the steps to publish a version. To change the code, follow [`CONTRIBUTING.md`](CONTRIBUTING.md).

To change how this project releases, follow [Change the release process](#change-the-release-process).

## Version format

This project uses _Year-Month-Patch_ versioning, `YY.m.patch`:

- `YY` is the last 2 digits of the year, such as `26` for 2026.
- `m` is the month number, such as `4` for April and `12` for December.
- `patch` is the release number within the month, starting at `0`.

For example, `26.4.2` is the third release in April 2026. Releases happen at least once a month.

## What a release publishes

A version tag is `YY.m.patch` with an optional suffix, such as `26.12.1` or `26.12.1-rc.1`, with no `v`. Pushing a version tag starts the release workflows. `Release Docker` checks the tag before it builds anything. It stops when the tag breaks the version format or the tagged commit is missing from `main`.

The `Draft release notes` workflow keeps a draft release, with notes for every pull request merged into `main`.

### Release approval

`Release Docker` publishes from a job that uses the `release` environment. When the environment has a required reviewer, that job waits until the reviewer approves it, so a pushed tag publishes nothing by itself. Only version tags can deploy to the environment, and only its jobs read its secrets.

To create the environment, run the following command in the project's root directory:

```bash
curl -fsSL https://getscaffold.dev/install.sh | bash -s -- github
```

The command needs [GitHub CLI](https://cli.github.com) and a GitHub token in `SCAFFOLD_GITHUB_TOKEN`. It applies every section of [GitHub repository setup](https://getscaffold.dev/github), including the `tags` ruleset, which lets only the Maintain and Admin roles create, move or delete tags. When the environment has no reviewers, the command makes the token's user its reviewer. To pick the reviewers, add `--github-release-reviewers=LOGIN1,LOGIN2` to the command. Any option turns off the prompts, so the command also deletes the labels that aren't in its list. To keep them, add `--no-github-labels-prune` too.

Confirm that the output has a `Release environment: created`, `updated` or `unchanged` line before you store a secret in the environment. An environment with deployment rules from before keeps them. Under **Settings > Environments > release**, add a `*.*.*` tag rule when no rule matches your version tags. Then delete every branch rule and every tag rule that matches more than your version tags, such as `*`. Then check that **Required reviewers** lists at least 1 maintainer.

A job reads the environment's secrets only when it runs from a version tag. Without this policy, a collaborator with write access can push a branch whose workflow uses the environment and read its secrets.

### Docker image

`Release Docker` builds the image for `linux/amd64` and `linux/arm64`. It pushes 1 build to 2 registries, tagged with the version and `latest`:

- `drevops/ci-runner` on Docker Hub
- `ghcr.io/drevops/ci-runner` on GitHub Container Registry (GHCR)

Both copies share the same digest. Each image carries build provenance, an SBOM and a signed build attestation, stored in its registry next to the image. [`SECURITY.md`](SECURITY.md) shows how to verify it.

The build runs in the QEMU binfmt and BuildKit images that the workflow pins by tag and digest. Renovate updates both pins.

Every push to `main` also pushes a `canary` image to both registries after the `Test` workflow passes.

`Release Docker` and the canary job of `Test` sign in to Docker Hub with the `DOCKER_USER` and `DOCKER_PASS` secrets. `Release Docker` reads them from the `release` environment, which only version tags can deploy to. The canary job of `Test` reads them from the `canary` environment, which only `main` can deploy to. A workflow on a pull request or another branch can't read them, so it can't push to the project's Docker Hub image. The environments don't cover GHCR: any workflow in the repository that requests `packages: write` can push to the GHCR package with its `GITHUB_TOKEN`.

To store the Docker Hub credentials:

1. Create both environments. In the project's root directory, run the following command:

   ```bash
   curl -fsSL https://getscaffold.dev/install.sh | bash -s -- github
   ```

   It creates the `release` environment as [Release approval](#release-approval) describes. Confirm that the output also has a `Canary environment: created`, `updated` or `unchanged` line. Then check under **Settings > Environments > canary** for a `main` branch rule, and add it when it's missing. Then delete every other rule, because it lets another branch read the credentials.

2. Store your Docker Hub username and a Docker Hub access token in both environments. Use a token, never the account password. Each command prompts for its value:

   ```bash
   gh secret set DOCKER_USER --env release --repo drevops/ci-runner
   gh secret set DOCKER_PASS --env release --repo drevops/ci-runner
   gh secret set DOCKER_USER --env canary --repo drevops/ci-runner
   gh secret set DOCKER_PASS --env canary --repo drevops/ci-runner
   ```

3. Delete every other copy of `DOCKER_USER` and `DOCKER_PASS`, as repository secrets or in another environment. A job that uses an environment also reads repository secrets, so the policies protect the credentials only after the other copies are gone.

To publish to another Docker Hub image name, set the `DOCKER_IMAGE` repository variable on the **Variables** tab of **Settings > Secrets and variables > Actions**.

`Release Docker` and the canary job sign in to GHCR with the workflow's `GITHUB_TOKEN`, so GHCR needs no secret. The GHCR image name follows the repository name. A new organization package can start out private, and anonymous pulls of a private package fail. After the first push to GHCR, make the package public:

1. Open the `ci-runner` package on the organization's [**Packages**](https://github.com/orgs/drevops/packages) page.
2. Click **Package settings**.
3. Under **Danger Zone**, click **Change visibility**, select **Public** and confirm.
4. Confirm that the package page lists `drevops/ci-runner` as its repository.

### GitHub release

The GitHub release holds the release notes and no assets. Published releases are immutable, so publish the release after the image is out.

To name the draft release after the next `YY.m.patch` version, add a `RELEASE_VERSION_SCHEME` repository variable with the value `calver` on the **Variables** tab.

## Release a version

A release of this project starts with a version tag pushed from a local clone. Only the maintain and admin roles can push version tags.

To release a version:

1. Update the local `main` branch:

   ```bash
   git switch main
   git pull
   ```

2. List the existing tags and pick the next version, such as `26.12.1`:

   ```bash
   git tag --sort=-creatordate --list
   ```

3. Tag the latest commit on `main` and push the tag:

   ```bash
   git tag 26.12.1
   git push origin 26.12.1
   ```

4. On the **Actions** tab, open the `Release Docker` run for the tag.

   When the run shows **Review deployments**, click it, select `release` and click **Approve and deploy**.

   Confirm that the run passes.
5. Verify the pushed images with the commands in [`SECURITY.md`](SECURITY.md). Confirm that the GHCR image pulls on both architectures without signing in:

   ```bash
   docker logout ghcr.io
   docker pull --platform linux/amd64 ghcr.io/drevops/ci-runner:26.12.1
   docker pull --platform linux/arm64 ghcr.io/drevops/ci-runner:26.12.1
   ```
6. On the **Releases** page, click **Edit** on the draft release. Set the tag to the version you pushed, edit the notes and click **Publish release**.

## Change the release process

The maintainers decide how this project releases. To change where a release starts or where its assets get built, change the release workflows in `.github/workflows`.

When the process changes, update this guide in the same pull request as the workflow change. Keep these parts of the guide current:

- Where a release starts, and the commands or buttons that start it
- What each workflow publishes, and where
- The secrets and settings each workflow needs
- The checks that confirm a release worked

The [Scaffold release documentation](https://getscaffold.dev/ci/release) explains each release workflow in depth.
