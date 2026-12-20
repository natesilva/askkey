# Design

## Context

- `askkey.app` contains one executable, `askkey-app`, and a link `askkey` in `Contents/MacOS`. `Entry.swift` opens the window only when the program name is `askkey-app`. Links named `askkey` or `ak` run the command line tool.
- `CommandLineTool` checks only `~/.local/bin`. `CommandLineTool.state` compares the symbolic link destination string with the program path. A Homebrew link leads through `Caskroom/askkey/<version>/askkey.app`, so this comparison would report a working link as stale.
- `AgentSkill` already compares resolved paths for the same reason.
- `natesilva/homebrew-tap` contains the `boxcar` cask and a tap README. Its cask uses the GitHub release zip, Sparkle appcast livecheck, `auto_updates true`, and `depends_on macos: :sequoia`. The boxcar release script is the model for the cask update.
- Homebrew cask `binary` stanzas create symbolic links in `HOMEBREW_PREFIX/bin`. Homebrew removes them on uninstall. Homebrew's `auto_updates` upgrade path refreshes the cask paths and binary links when the app updated itself through Sparkle.
- `scripts/release.sh` currently runs preflight checks, builds and notarizes the app, rehearses the feed update, creates the GitHub release, and then publishes the feed.

## Goals / Non-Goals

**Goals:**
- A Homebrew install provides `askkey.app`, `askkey`, and `ak` without opening the app.
- `brew upgrade` and Sparkle both replace the same app, and the Homebrew links keep working.
- The Setup page recognizes Homebrew links and does not offer a duplicate installation in `~/.local/bin`.
- A cask update failure after the release is recoverable by rerunning one idempotent command.

**Non-Goals:**
- A Homebrew formula, bottles, or a new tap. The existing `natesilva/homebrew-tap` is used.
- Finding Homebrew prefixes outside the standard paths and `HOMEBREW_PREFIX`.
- Moving command links created by the app into Homebrew's folders or removing duplicates.
- Removing secrets or keychain items during Homebrew uninstall.
- Replacing Sparkle with Homebrew for update checks.

## Decisions

### Cask installs the app and links in Homebrew's bin folder

The cask declares `app "askkey.app"` and two `binary` artifacts:

```ruby
binary "askkey.app/Contents/MacOS/askkey"
binary "askkey.app/Contents/MacOS/askkey", target: "ak"
```

The `binary` source resolves through the Caskroom app link to `/Applications/askkey.app/Contents/MacOS/askkey`. The resulting links in Homebrew's bin folder point to the Caskroom path. Homebrew owns those links and removes them on uninstall.

Alternatives:
- Link into `~/.local/bin` with `target` paths. Rejected because Homebrew would manage files outside its prefix, and a foreign file in that folder would make cask installation fail.
- Install only the app and let the Setup page create `~/.local/bin` links. Rejected because a Homebrew install would not provide the commands immediately.

The cask uses `livecheck` against `https://natesilva.github.io/askkey/appcast.xml` with the Sparkle `short_version` strategy. `auto_updates true` tells Homebrew that Sparkle can update the app, so `brew upgrade` does not reinstall a version that the app already has.

### App checks standard Homebrew folders and resolved targets

`CommandLineTool` checks the following directories for command links:

```text
$HOMEBREW_PREFIX/bin   when the variable is set
/opt/homebrew/bin
/usr/local/bin
~/.local/bin
```

The app does not run `brew` to find its prefix. Standard Apple silicon and Intel installations are covered, and `HOMEBREW_PREFIX` covers a shell that exports a custom prefix. Duplicate directories have no effect.

A command counts as installed when a symbolic link in any candidate folder resolves to the app's command line program. The check resolves links on both sides, using the same approach as `AgentSkill`. The app uses this state for each command name, `askkey` and `ak`, separately.

The Setup page shows the same "Installed" state as before. When a working link exists in a Homebrew folder, the page names that folder, for example "Installed by Homebrew in /opt/homebrew/bin", and does not offer a missing link in `~/.local/bin` for that command. A stale link in `~/.local/bin` to another copy of the app can come first on `PATH` and start the other copy, so the page still offers to repair it. It shows the `~/.local/bin` `PATH` note only when no Homebrew link supplies the command. A stale or foreign file in a Homebrew folder is not counted and is never changed by the app.

The install action still writes only `~/.local/bin`. It creates a missing link only for a command name that has no working link in any candidate folder, and it replaces a stale link to another copy even when a Homebrew link exists. The existing rule to keep foreign files applies as before.

### Cask publication runs after the feed

A new `scripts/publish-cask.sh` script takes the release zip path and an optional `--dry-run` flag. It reads the version from the zip, computes the SHA-256, clones `natesilva/homebrew-tap`, updates the `version` and `sha256` lines in `Casks/askkey.rb`, and commits locally. It runs a push dry run for `--dry-run` and pushes to the tap default branch otherwise. If the cask already has the same version and SHA-256, it exits successfully without a commit. It fails if the tap has no `askkey` cask or if the cask version already equals the release with a different SHA-256.

`scripts/release.sh` calls the script with `--dry-run` after notarization and before `gh release create`, next to the feed rehearsal. After `publish-feed.sh` succeeds, it calls the script for real. If the cask cannot be prepared, the release stops before the tag and GitHub release. If the final cask push fails, the release exists and the feed is available, and the command prints the recovery command:

```text
mise exec -- scripts/publish-cask.sh dist/askkey-<version>.zip
```

This follows the existing feed publication order and recovery model.

### Sparkle stays unchanged

The app's updater and `Info.plist` settings do not change. A release build installed with Homebrew keeps the same Sparkle controls and automatic checks. Sparkle replaces `/Applications/askkey.app`. The Caskroom app link still leads to that path, so the Homebrew command links resolve to the new app. If Homebrew later upgrades the cask, it updates its Caskroom paths and recreates the links.

## Risks / Trade-offs

- [Homebrew uses a custom prefix and the app was launched without `HOMEBREW_PREFIX`] -> The Setup page offers the `~/.local/bin` installation, which still works. Standard prefixes cover normal installations.
- [A person installed the app by hand and later with Homebrew] -> Both link sets can exist. The Setup page shows the Homebrew folder and does not remove the older links. Both point to the same app path.
- [Homebrew uninstall leaves `~/.local/bin` links created by the app] -> Homebrew removes only its own links. The remaining links become stale, which the app already detects when installed again.
- [Sparkle and Homebrew update the app at the same time] -> Accepted risk from the Sparkle change. Each leaves a signed app at the same path, and the command links resolve through that path.
- [Tap push fails after the release and feed] -> The release and feed stay usable. The idempotent cask script can run again from the printed recovery command.

## Migration Plan

1. Commit `Casks/askkey.rb` with the current published version and SHA-256, and add the askkey row to the tap README.
2. Land the app link detection, cask publication script, release script changes, tests, and documents in askkey.
3. Publish the next release. The release script updates the cask after the feed.
4. Verify a fresh Homebrew install, `Check for Updates…` from that installation, `brew upgrade`, and `brew uninstall`.

To roll back, remove the askkey cask from the tap. Direct downloads and Sparkle updates do not depend on the cask. The app has no stored state from this change.
