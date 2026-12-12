# Releasing askkey

`scripts/release.sh` tests, builds, notarizes, and publishes a release. Run it with `mise run release`.

## Prerequisites

- The Developer ID signing identity and provisioning profile that `mise.toml` names (`ASKKEY_RELEASE_IDENTITY`, `ASKKEY_RELEASE_PROFILE`).
- A `notarytool` keychain profile with the name in `ASKKEY_NOTARY_PROFILE`. Check it with `xcrun notarytool history --keychain-profile askkey-notary`.
- `gh` authenticated for `natesilva/askkey`. Check it with `gh auth status`.

## Steps

1. Set the new version in `Sources/askkey/AskKeyCommand.swift` (`version:`).
2. Commit the change and push it to `main`.
3. Run `mise run release`.

The script stops before the build if:

- the working tree has uncommitted or untracked changes,
- `HEAD` is not the tip of `origin/main`,
- the tag `v<version>` already exists locally or on the remote,
- `gh` is not authenticated.

After notarization succeeds, the script creates the GitHub release `v<version>` at the built commit. It attaches `askkey-<version>.zip` and generates the release notes. If a test, the signature check, or notarization fails, the script creates no tag and no release.

## Verification

1. Download the zip from the release page into an empty directory.
2. Compare `shasum -a 256` of the download with the value that the script printed.
3. Unzip it and run `spctl --assess --type execute --verbose askkey.app`. The result is `accepted`.

## Recovery

If `gh release create` fails after it created the tag, delete the release and the tag, then run the script again:

```sh
gh release delete v<version> --cleanup-tag --yes
```
