# Tasks

## 1. Preflight checks

- [x] 1.1 Add the preflight to `scripts/release.sh` (fetch, clean tree, `HEAD` equals `origin/main`, tag absent locally and remotely, `gh auth status`). Verify: run with a dirty tree, then with an unpushed commit, then with an existing tag. Each run exits non-zero before `swift test`.
- [x] 1.2 Parse the version from `AskKeyCommand.swift` in the preflight and compare it with the built `Info.plist` version. Verify: a temporary mismatch makes the script fail before publication.

## 2. Publication

- [x] 2.1 Add `gh release create v<version> dist/askkey-<version>.zip --target <sha> --generate-notes` as the last step. Verify: after a test release (raise the version, push), `gh release view v<version>` lists the zip.
- [x] 2.2 Verify the published zip: download it into an empty directory, run `spctl --assess --type execute` on the unpacked app, and compare `shasum -a 256` with the local zip.
- [x] 2.3 Verify that a notarization failure creates no tag and no release (for example, with an invalid `ASKKEY_NOTARY_PROFILE`).

## 3. Documentation

- [x] 3.1 Write `docs/RELEASING.md` (prerequisites, version bump, `mise run release`, verification, recovery from a failed upload). Verify: follow it from a clean checkout.
- [x] 3.2 Replace "has no release yet" in `README.md` and point the Install section to the GitHub release page. Verify: the link resolves after the first release.
