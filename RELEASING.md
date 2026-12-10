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

### Docker image

`Release Docker` builds the image for `linux/amd64` and `linux/arm64`. It pushes 1 build to 2 registries, tagged with the version and `latest`:

- `drevops/ci-runner` on Docker Hub
- `ghcr.io/drevops/ci-runner` on GitHub Container Registry (GHCR)

Both copies share the same digest. Each image carries build provenance, an SBOM and a signed build attestation, stored in its registry next to the image. [`SECURITY.md`](SECURITY.md) shows how to verify it.

Every push to `main` also pushes a `canary` image to both registries after the `Test` workflow passes.

To add the Docker Hub secrets that `Release Docker` signs in with:

1. In the repository, open **Settings > Secrets and variables > Actions**.
2. On the **Secrets** tab, add a `DOCKER_USER` secret with your Docker Hub username.
3. Add a `DOCKER_PASS` secret with a Docker Hub access token. Use a token, never the account password.

To publish to another Docker Hub image name, set the `DOCKER_IMAGE` repository variable on the **Variables** tab of the same page.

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

4. On the **Actions** tab, open the `Release Docker` run for the tag. Confirm that the run passes.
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
