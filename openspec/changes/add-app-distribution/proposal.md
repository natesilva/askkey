# Proposal

## Why

askkey can only be installed by building it from source with your own signing identity. Other people need a notarized app that installs its command line tool itself.

## What Changes

- Add a release script that builds, signs, notarizes, and staples `askkey.app`, and packs it into a versioned zip.
- Build the release for Apple silicon and Intel.
- Open a window when the user opens `askkey.app`. It has one function: install the command line tool.
- Install the links `askkey` and `ak` in `~/.local/bin` or `~/bin` if one is on the user's `PATH`, without a password. Otherwise install them in `/usr/local/bin`, after macOS asks for an administrator password.
- Set the version to 0.2.0.

Not in this change: listing, creating, deleting, or viewing secrets in the app; installing `SKILL.md` for agents; a disk image, Homebrew package, update mechanism, or publishing the zip anywhere; removing the links.

## Capabilities

### New Capabilities

- `app-distribution`: how a release of askkey is produced and what a user receives.
- `cli-installation`: what the app does when the user opens it, and how it installs the command line tool.

### Modified Capabilities

None.

## Impact

- `Sources/askkey` gains a SwiftUI window in the same executable.
- New `scripts/release.sh`; changes to `scripts/bundle.sh`, `mise.toml`, and `README.md`.
- Needs notarization credentials stored once with `xcrun notarytool store-credentials`. Notarization uploads the app to Apple.
