# Contributing

Thank you for considering a contribution to this project. Follow this guide to build the image and run the same linters and tests that CI runs on your pull request. Run the commands from the repository root. To release a version, follow [`RELEASING.md`](RELEASING.md).

## Docker

Lint the `Dockerfile` and build the image:

```bash
docker run --rm -i hadolint/hadolint < Dockerfile
docker build -t drevops/ci-runner:test-ci .
```

## Test the image

[Goss](https://github.com/goss-org/goss) tests the image environment from the host against `goss.yaml`, through its `dgoss` wrapper. The image itself leaves Goss out. Install Goss and run the tests:

```bash
curl -fsSL https://goss.rocks/install | sh
dgoss run -i drevops/ci-runner:test-ci
```

On arm64 hosts, such as Apple Silicon, the image builds natively. `dgoss` copies the Linux arm64 goss binary into the container, so point `GOSS_PATH` at it:

```bash
mkdir -p ~/bin

curl -L "https://github.com/goss-org/goss/releases/download/v0.4.9/goss-darwin-arm64" -o ~/bin/goss
chmod +x ~/bin/goss

curl -L "https://github.com/goss-org/goss/releases/download/v0.4.9/goss-linux-arm64" -o ~/bin/goss-linux-arm64
chmod +x ~/bin/goss-linux-arm64

curl -L "https://github.com/goss-org/goss/releases/download/v0.4.9/dgoss" -o ~/bin/dgoss
chmod +x ~/bin/dgoss

export GOSS_PATH=~/bin/goss-linux-arm64
~/bin/dgoss run -i drevops/ci-runner:test-ci
```

To print the versions of the bundled tools that the README lists:

```bash
./versions.js "drevops/ci-runner:test-ci"
```

## Add a tool

To add a tool to the image:

1. Add the installation `RUN` command to the `Dockerfile`. Put a `# renovate:` comment on the line before it that names the datasource and the package.
2. Add a version check to `goss.yaml`.
3. Add the tool to `versions-config.json` with its name, URL, version command and extraction regex.

Renovate updates each tool from its `# renovate:` comment and merges the update after CI passes. The merge publishes a `canary` image.

## Submit a change

Follow these rules for every pull request:

- Open the pull request against `main`.
- Cover every new tool with a check in `goss.yaml`.
- Make every check on the pull request pass. The `main` branch ruleset blocks the merge until they do.

The checks come from these workflows:

- `Test` lints the `Dockerfile`, builds the image and runs the Goss tests on amd64 and arm64.
- `Audit` scans the code with CodeQL.

To report a security issue, follow [`SECURITY.md`](SECURITY.md) instead of opening a pull request.
