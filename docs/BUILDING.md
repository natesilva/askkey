# Build askkey from source

## Requirements

- macOS 15 or later
- Xcode
- [mise](https://mise.jdx.dev)
- An Apple Developer account

## Signing setup

askkey must be signed with a provisioning profile of your own team, because the profile authorizes its keychain access group.

1. In the Apple Developer portal, create an App ID for the development build. Select no capabilities.
2. Create a "macOS App Development" profile for that App ID, and include your Mac.
3. Save the profile as `profiles/askkey_dev.provisionprofile`.

The defaults in `mise.toml` are for the author's team. To use your own, create `mise.local.toml`:

```toml
[env]
ASKKEY_TEAM_ID = "YOURTEAMID"
ASKKEY_RELEASE_ID = "com.example.askkey"
ASKKEY_DEV_ID = "com.example.askkey.dev"
ASKKEY_FEED_URL = ""
```

Keep `ASKKEY_FEED_URL` empty, or use your own feed and signing key. A build that uses the author's feed can install the author's update, which replaces your app and cannot read its secrets.

| Setting | Meaning |
|---|---|
| `ASKKEY_TEAM_ID` | your Team ID |
| `ASKKEY_RELEASE_ID` | identifier of the release build; the development build refuses to use it |
| `ASKKEY_DEV_ID` | identifier of the development build |
| `ASKKEY_DEV_PROFILE` | path of the development provisioning profile |
| `ASKKEY_DEV_IDENTITY` | signing certificate for the development build |
| `ASKKEY_RELEASE_PROFILE` | path of the Developer ID provisioning profile |
| `ASKKEY_RELEASE_IDENTITY` | signing certificate for the release build |
| `ASKKEY_FEED_URL` | address of the update feed for the release build; if it is empty, the app has no updater |
| `ASKKEY_UPDATE_PUBLIC_KEY` | public key that verifies the update feed and the updates |

The development build never has an updater. Do not name the folder of your checkout `sparkle`, because SwiftPM then confuses it with the Sparkle package.

For a release build, also create an App ID for `ASKKEY_RELEASE_ID` and a "Developer ID" profile for it. Save that profile as `profiles/askkey_release.provisionprofile`.

## Build and install

```sh
mise trust
mise run test
mise run install:dev
```

`install:dev` copies `askkey-dev.app` to `~/Applications` and links `~/.local/bin/askkey-dev` to the command line tool inside it. `~/.local/bin` must be on your `PATH`.

```sh
askkey-dev --help
```

The release build installs as `askkey`, with its own secrets:

```sh
mise run install:release
askkey --help
```

`install:release` does not notarize, so use that copy only on your own Mac. It also links `~/.local/bin/askkey` and `~/.local/bin/ak`. The app window and the command line tool use separate names, so opening one never starts the other.

## Make a release

Notarization needs credentials once. Create an app-specific password at account.apple.com, then run:

```sh
xcrun notarytool store-credentials askkey-notary --apple-id YOU@example.com --team-id YOURTEAMID
```

Then run `mise run release`. The command runs the tests, builds for Apple silicon and Intel, signs, uploads the app to Apple for notarization, writes `dist/askkey-<version>.zip`, and publishes the GitHub release. [RELEASING.md](RELEASING.md) lists the steps and the checks. The Intel version was run only under Rosetta, not on Intel hardware.
