# Proposal

## Why

askkey has no updater, so a person who installed 0.3.0 gets a security fix only if they look at the release page and install the new version by hand. Releases are now published on GitHub, and a Homebrew cask will follow, so the update mechanism must work together with Homebrew.

## What Changes

- The askkey window checks for a new version with Sparkle, at most once a day by default, and offers to install it.
- The app menu gets "Check for Updates…", and the setup page gets a switch for automatic checks.
- The command line tool never checks for updates and never runs updater code. A person who uses only the command line gets updates when they open the window, or later through Homebrew.
- An update is installed only if askkey's own update signing key signed both the update and the feed that lists it.
- The development build contains no update feed and shows no update controls.
- The release command publishes a signed update feed on GitHub Pages after it creates the GitHub release. It fails before the build if the build number is not higher than the last published one.
- The app name, the path of the command line tool in the app, and the version format become requirements, because command links and the later cask depend on them.
- The README states that the window contacts GitHub to check for updates, and how to turn this off.

Out of scope: the Homebrew cask, detection of command links that Homebrew creates, release notes in the update dialog, beta channels, and binary delta updates.

## Capabilities

### New Capabilities

- `app-updates`: how the askkey window finds, verifies, and installs a new version, and what the person controls.

### Modified Capabilities

- `app-distribution`: a release also publishes a signed update feed, requires an increasing build number, and keeps the names, paths, and version format that updaters and Homebrew depend on.

## Impact

- **Code:** `Package.swift`, `Package.resolved`, `Sources/askkey/AskKeyApp.swift`, `Sources/askkey/SetupPage.swift`, and new files for the updater and its setup section.
- **Scripts and settings:** `scripts/bundle.sh`, `scripts/release.sh`, `mise.toml`.
- **Documents:** `README.md`, `docs/BUILDING.md`, `docs/RELEASING.md`, `docs/security-checklist.md`, `docs/platform-findings.md`.
- **Dependency:** Sparkle 2.11 or later. Sparkle is the first third-party code other than `swift-argument-parser` in the program that can read secrets.
- **Manual setup, once:** create the update signing key and an offline backup, create the `gh-pages` branch, and enable GitHub Pages for `natesilva/askkey`.
- **Other change:** `publish-github-release` adds requirements to the same `app-distribution` spec and is still open. Archive it before this change.
- **Existing users:** version 0.3.0 has no updater. Its users install the next version by hand once.
