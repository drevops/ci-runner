# Security policy

This page is for anyone who finds a security issue in this project or wants to check that a release came from it.

## Supported versions

Security fixes go into the latest release only. Before you report an issue, confirm that it affects the latest release or `main`.

## Report a vulnerability

Report a vulnerability privately, so it stays hidden until a fix is out. Use either channel:

- Open a [private security advisory](https://github.com/drevops/ci-runner/security/advisories/new). The same form opens from **Report a vulnerability** on the repository's **Security** tab.
- Email security@drevops.com.

Keep the details out of public issues, pull requests and discussions.

Include the following in your report:

- The affected version, or the commit on `main`
- What an attacker can do with the issue
- The steps to reproduce it, with a proof of concept when you have one
- Any fix or workaround you know of

## What happens after you report

We reply to every report within 14 days. When we confirm the issue, we agree a disclosure date with you and prepare the fix in a private fork.

We disclose the issue in a GitHub security advisory, published with the release that fixes it. The advisory credits you unless you ask to stay anonymous, and it carries a CVE identifier when the issue needs one.

## Verify a Docker image

Each release image published from a public repository carries a build provenance attestation. Check it with [GitHub CLI](https://cli.github.com/). The check passes only for an image that `release-docker.yml` built from the release's tag:

```bash
gh attestation verify oci://drevops/ci-runner:TAG --repo drevops/ci-runner --cert-identity-regex '^https://github\.com/(?i:drevops/ci-runner)/\.github/workflows/release-docker\.yml@refs/tags/\QTAG\E$'
```

To verify the image on GitHub Container Registry:

```bash
gh attestation verify oci://ghcr.io/drevops/ci-runner:TAG --repo drevops/ci-runner --cert-identity-regex '^https://github\.com/(?i:drevops/ci-runner)/\.github/workflows/release-docker\.yml@refs/tags/\QTAG\E$'
```

Replace both `TAG` occurrences with the release's version tag, such as `26.12.1`, which is also the image tag. The `latest` and `canary` tags have no release tag to check against, so verify a version-tagged image. The attestation names the repository with its exact case, so `(?i:...)` matches the repository in any case. `\Q...\E` matches the tag literally. A name without a registry resolves to Docker Hub.

