# Design

## Context

`scripts/release.sh` runs the tests, builds with `scripts/bundle.sh release`, notarizes, staples, and writes `dist/askkey-<version>.zip`. The version comes from `askkey --version`, which reads a constant in `Sources/askkey/AskKeyCommand.swift`. `CFBundleVersion` is the commit count. boxcar's `scripts/release.sh` creates the release with `gh release create`.

## Goals / Non-Goals

**Goals:**
- A published zip always matches a commit that exists on `origin/main`.
- Cheap checks fail before the slow build and notarization.

**Non-Goals:**
- Homebrew cask, Sparkle appcast, App Store packaging.
- Automatic version bumps.

## Decisions

1. **Preflight at the top of `release.sh`.** The script runs `git fetch origin main --tags`, then checks `git status --porcelain`, `git rev-parse HEAD` against `origin/main`, the tag, and `gh auth status`. Alternative: check in a separate script. A single script keeps one entry point (`mise run release`).
2. **Version read from source before the build.** The preflight reads the version constant from `AskKeyCommand.swift` with `sed`, so the tag check runs before the slow build. After the build, the script compares this value with the `CFBundleShortVersionString` in `Info.plist` and fails on a mismatch. Alternative: run `askkey --version` first. Rejected, because it needs a build.
3. **`gh release create v<version> --target <sha> --generate-notes`.** `--target` uses the exact built commit, so the tag cannot point to a later commit. The release is the last step, after the zip exists. Alternative: create a draft first. Rejected: a draft adds a manual publish step.
4. **No new tools.** `gh` and `git` are already used on the release machine.

## Risks / Trade-offs

- [The `sed` version parse breaks if the constant moves] → The final comparison with `Info.plist` fails the release before publication.
- [The release fails after the GitHub release exists, for example on upload] → `gh release create` uploads the asset in the same command; if it fails, the user deletes the tag and release, then re-runs. Document this in `docs/RELEASING.md`.
- [Notarization takes minutes] → The preflight checks run first.
