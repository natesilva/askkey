# Proposal

## Why

`scripts/release.sh` produces a notarized zip in `dist/`, but a person must upload it to GitHub and create the tag by hand. The README states that askkey has no release yet. The Mac App Store is not an option, because the sandbox blocks the CLI link and the agent skill links, so GitHub Releases is the distribution channel.

## What Changes

- `release.sh` checks the repository state before it builds: clean working tree, `HEAD` equal to `origin/main`, tag `v<version>` absent, and `gh` authenticated.
- After the zip exists, `release.sh` creates the GitHub release `v<version>` at the built commit, attaches the zip, and generates the release notes.
- A failed check or build creates no tag and no release.
- Add `docs/RELEASING.md` with the prerequisites, the steps, and the verification.
- Update the README install section to point to the GitHub release page.

Out of scope: Homebrew cask, Sparkle updates, Mac App Store.

## Capabilities

### New Capabilities

### Modified Capabilities
- `app-distribution`: a release is published as a tagged GitHub release with the zip attached, and the release command refuses to build from an unpublished or modified source tree.

## Impact

- `scripts/release.sh`, `mise.toml` (no change expected), `docs/RELEASING.md`, `README.md`.
- Requires `gh` authenticated for `natesilva/askkey` on the release machine.
