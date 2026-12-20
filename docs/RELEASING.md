# Releasing askkey

`scripts/release.sh` tests, builds, checks, notarizes, and publishes a release. Run it with `mise run release`.

## Prerequisites

- The Developer ID signing identity and provisioning profile that `mise.toml` names (`ASKKEY_RELEASE_IDENTITY`, `ASKKEY_RELEASE_PROFILE`).
- A `notarytool` keychain profile with the name in `ASKKEY_NOTARY_PROFILE`. Check it with `xcrun notarytool history --keychain-profile askkey-notary`.
- `gh` authenticated for `natesilva/askkey`. Check it with `gh auth status`.
- The update signing key in the login keychain. See [Update signing key](#update-signing-key).
- Push access to the `gh-pages` branch, which holds the update feed. See [Update feed](#update-feed).
- Push access to the Homebrew tap repository `natesilva/homebrew-tap` over SSH. The cask is `Casks/askkey.rb`.
- At least one secret in the release build of askkey on this Mac. The security checks need an item that other programs cannot read.
- Xcode with its macOS SDK. Check it with `xcrun --sdk macosx --show-sdk-version`.

## Update signing key

askkey installs an update only if this key signed the feed and the zip. The key belongs to askkey only. Do not use the key of another app.

Create the key once. `swift package resolve` downloads the Sparkle tools.

```sh
swift package resolve
.build/artifacts/sparkle/Sparkle/bin/generate_keys --account askkey
```

Put the public key that the command prints into `ASKKEY_UPDATE_PUBLIC_KEY` in `mise.toml`. Then export the private key to a file outside the repository that only you can read, store the file offline, and delete the local copy:

```sh
(umask 077 && .build/artifacts/sparkle/Sparkle/bin/generate_keys --account askkey -x ~/askkey-update-key.txt)
```

If the key is lost, installed apps accept no further updates, and each user must install the next version by hand. To restore the key on another Mac, use `generate_keys --account askkey -f ~/askkey-update-key.txt`.

## Update feed

The feed is `appcast.xml` on the `gh-pages` branch. GitHub Pages serves it at the address in `ASKKEY_FEED_URL`. Create the branch once with an empty feed:

```sh
git clone https://github.com/natesilva/askkey.git build/pages
cd build/pages
git switch --orphan gh-pages
cat > appcast.xml <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
    <channel>
        <title>askkey</title>
    </channel>
</rss>
XML
git add appcast.xml
git commit -m "chore(appcast): create the update feed"
git push origin gh-pages
```

Then turn on GitHub Pages for the branch `gh-pages` and the folder `/` in the repository settings, and check the address:

```sh
curl -fsS https://natesilva.github.io/askkey/appcast.xml
```

## Homebrew cask

The cask is `Casks/askkey.rb` in `natesilva/homebrew-tap`. It installs `askkey.app` and the commands `askkey` and `ak` in Homebrew's bin folder. It declares `auto_updates true`, so `brew upgrade` does not replace an app that Sparkle already updated to the same version.

`scripts/publish-cask.sh` updates the cask version and SHA-256 from a release zip and pushes the tap commit. It can run again after a failure. `scripts/release.sh` runs it with `--dry-run` before the GitHub release and for real after the update feed is published.

## Steps

1. Set the new version in `Sources/askkey/AskKeyCommand.swift` (`version:`).
2. Commit the change and push it to `main`.
3. Run `mise run release`.

The script stops before the build if:

- the working tree has uncommitted or untracked changes,
- `HEAD` is not the tip of `origin/main`,
- the tag `v<version>` already exists locally or on the remote,
- `gh` is not authenticated,
- the `gh-pages` branch has no feed,
- the feed is not valid XML, or the build number (the commit count) is not higher than every build number in the feed,
- `Package.resolved` does not match `Package.swift`,
- the update signing key is not in the keychain, or it does not match `ASKKEY_UPDATE_PUBLIC_KEY`.

After the build, the script runs `scripts/check-security.sh`, which does the [automated security checks](security-checklist.md#automated-checks). To run them without a release, use `mise run build:release` and then `mise run check:security`.

After notarization succeeds, the script runs `scripts/publish-feed.sh --dry-run`, which signs the new feed but does not publish it, and `scripts/publish-cask.sh --dry-run`, which checks that the cask update can be prepared. It then creates the GitHub release `v<version>` at the built commit, attaches `askkey-<version>.zip`, and generates the release notes. It runs `scripts/publish-feed.sh`, which adds the version to the latest feed on `gh-pages` and pushes it, and then runs `scripts/publish-cask.sh`, which updates the cask in the tap and pushes it. If a test, a security check, notarization, the signing of the feed, or the cask rehearsal fails, the script creates no tag and no release.

## Verification

1. Download the zip from the release page into an empty directory.
2. Compare `shasum -a 256` of the download with the value that the script printed.
3. Run `unzip askkey-<version>.zip` and then `spctl --assess --type execute --verbose askkey.app`. The result is `accepted`.
4. Run `curl -fsS https://natesilva.github.io/askkey/appcast.xml`. The feed lists the new version. GitHub Pages can need a few minutes.
5. Open the previous version and choose "Check for Updates…". The app offers the new version and installs it.
6. Run `brew update && brew audit --cask --online natesilva/tap/askkey`. It reports no problems.
7. Run `brew install --cask natesilva/tap/askkey`. Verify `askkey --version` and `ak --help` run the command line tool, and the Setup page names the Homebrew bin folder and shows no install button.
8. Run `brew uninstall --cask askkey`. Verify the app and both Homebrew command links are removed.

## Recovery

If `gh release create` fails after it created the tag, delete the release and the remote tag. Then delete the local tag if the script fetched it. Run the script again:

```sh
gh release delete v<version> --cleanup-tag --yes
git tag -d v<version>
```

If the local tag does not exist, `git tag -d` prints an error. You can ignore that error.

If the publication of the feed fails, the GitHub release exists, but installed apps do not see it. Correct the cause and publish the feed again. The command uses the latest feed, so it keeps the changes of other maintainers:

```sh
mise exec -- scripts/publish-feed.sh dist/askkey-<version>.zip
```

If the publication of the cask fails, the GitHub release and the update feed exist, but Homebrew does not list the new version. Correct the cause and publish the cask again:

```sh
mise exec -- scripts/publish-cask.sh dist/askkey-<version>.zip
```

To withdraw a release, remove its `<item>` from `appcast.xml` on `gh-pages`, sign the feed again, and push it:

```sh
.build/artifacts/sparkle/Sparkle/bin/sign_update --account askkey appcast.xml
```

Then publish a fixed version. An app that already has the withdrawn version does not go back to an older one.
