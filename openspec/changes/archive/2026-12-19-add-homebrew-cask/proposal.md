# Proposal

## Why

People who install askkey with Homebrew need to install, upgrade, and remove it with Homebrew, and they need the `askkey` and `ak` commands without another setup step. The existing `natesilva/homebrew-tap` already distributes boxcar, and the Sparkle design expects a cask to follow the update feed. Sparkle updates must continue to work for direct downloads and for Homebrew installations.

## What Changes

- Add an `askkey` cask to `natesilva/homebrew-tap`. The cask installs `askkey.app` and links `askkey` and `ak` in Homebrew's bin folder. It declares `auto_updates true`, requires macOS 15, and uses the signed update feed for livecheck.
- The release command updates the cask version and SHA-256 in the tap after it publishes the signed update feed. A dry run checks the tap update before the GitHub release exists. If the tap push fails, the command fails with a recovery command.
- The Setup page of the app recognizes working command links in Homebrew's bin folders. It shows those commands as installed, names the Homebrew folder, and does not offer to install a second copy in `~/.local/bin`. The app never writes to Homebrew's folders.
- Sparkle remains unchanged. A Sparkle update replaces `/Applications/askkey.app`, and the Homebrew links continue to resolve to the new app.
- Update `README.md` and `docs/RELEASING.md` with the Homebrew install command, release prerequisites, verification, and recovery.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `app-distribution`: the release also publishes the cask to the existing tap, with the cask fields and failure recovery that the distribution depends on.
- `cli-installation`: the Setup page treats working links in Homebrew's bin folders as installed and does not offer a duplicate installation.
- `app-updates`: a Sparkle update keeps Homebrew-created command links working, and Homebrew remains a second update path to the same app.

## Impact

- **Code:** `Sources/AskKeyCore/CommandLineTool.swift`, `Sources/AskKeyCore/LinkState.swift` if needed, `Sources/askkey/CommandLineToolView.swift`, and their tests.
- **Scripts:** `scripts/release.sh` and a new idempotent script that updates the cask in the tap.
- **Tap repository:** new `Casks/askkey.rb` and an updated `README.md` in `natesilva/homebrew-tap`.
- **Documents:** `README.md`, `docs/RELEASING.md`, and the `app-distribution`, `cli-installation`, and `app-updates` specifications.
- **Manual prerequisite:** push access to `natesilva/homebrew-tap` on the release machine.
- **Dependencies:** none added to the app.
