# askkey

Keychain secrets that macOS releases only after you approve. This project is in development. It can store and list secrets, but cannot release them yet.

## Requirements

- macOS 15 or later
- Xcode
- [mise](https://mise.jdx.dev)
- An Apple Developer account

## Build settings

askkey must be signed with a provisioning profile of your own team, because the profile authorizes its keychain access group.

1. In the Apple Developer portal, create an App ID for the development build. Select no capabilities.
2. Create a "macOS App Development" profile for that App ID, and include your Mac.
3. Save the profile as `profiles/askkey_dev.provisionprofile`.

The defaults in `mise.toml` are for the author's team. To replace them, create `mise.local.toml`:

```toml
[env]
ASKKEY_TEAM_ID = "YOURTEAMID"
ASKKEY_RELEASE_ID = "com.example.askkey"
ASKKEY_DEV_ID = "com.example.askkey.dev"
```

| Setting | Meaning |
|---|---|
| `ASKKEY_TEAM_ID` | your Team ID |
| `ASKKEY_RELEASE_ID` | identifier of the release build; the development build refuses to use it |
| `ASKKEY_DEV_ID` | identifier of the development build |
| `ASKKEY_DEV_PROFILE` | path of the development provisioning profile |
| `ASKKEY_DEV_IDENTITY` | signing certificate for the development build |

## Build and install

```sh
mise trust
mise run test
mise run install:dev
```

`install:dev` copies `askkey-dev.app` to `~/Applications` and links `~/.local/bin/askkey-dev` to the program inside it. `~/.local/bin` must be on your `PATH`.

```sh
askkey-dev --help
```
