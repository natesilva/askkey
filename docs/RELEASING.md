# Releasing askkey

`scripts/release.sh` tests, builds, notarizes, and publishes a release. Run it with `mise run release`.

## Prerequisites

- The Developer ID signing identity and provisioning profile that `mise.toml` names (`ASKKEY_RELEASE_IDENTITY`, `ASKKEY_RELEASE_PROFILE`).
- A `notarytool` keychain profile with the name in `ASKKEY_NOTARY_PROFILE`. Check it with `xcrun notarytool history --keychain-profile askkey-notary`.
- `gh` authenticated for `natesilva/askkey`. Check it with `gh auth status`.
- Xcode with its macOS SDK. If `xcrun --show-sdk-version` selects a missing Command Line Tools SDK, set `DEVELOPER_DIR` and `SDKROOT` to the Xcode developer directory and macOS SDK before running the release.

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
3. Run `unzip askkey-<version>.zip` and then `spctl --assess --type execute --verbose askkey.app`. The result is `accepted`.

## Recovery

If `gh release create` fails after it created the tag, delete the release and the remote tag. Then delete the local tag if the script fetched it. Run the script again:

```sh
gh release delete v<version> --cleanup-tag --yes
git tag -d v<version>
```

If the local tag does not exist, `git tag -d` prints an error. You can ignore that error.
