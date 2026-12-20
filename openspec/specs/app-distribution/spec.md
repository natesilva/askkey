# app-distribution Specification

## Purpose

Defines how a release of askkey is produced, so that other people can run it on their Macs without building it.

## Requirements

### Requirement: One command produces a release
One command SHALL produce a notarized `askkey.app` with a stapled ticket, and a zip of it whose name contains the version.

#### Scenario: Successful release
- **WHEN** the release command succeeds
- **THEN** Gatekeeper accepts the app in the zip, also on a Mac without a network connection

### Requirement: A failed release leaves nothing to ship
The release command MUST fail, and MUST NOT leave a zip, if a test, the signature check, or notarization fails.

#### Scenario: Notarization rejects the app
- **WHEN** Apple does not accept the submission
- **THEN** the command fails, shows how to read Apple's log, and no zip exists

### Requirement: Supported Macs
A release SHALL run natively on Apple silicon and Intel Macs with macOS 15 or later.

#### Scenario: Architectures
- **WHEN** the release program is inspected
- **THEN** it contains an arm64 and an x86_64 version

### Requirement: A release is listed in the update feed
After the GitHub release exists, the release command SHALL publish a signed update feed that lists the new version, its build number, the download address of the release zip, and the signature of that zip.

#### Scenario: Successful release
- **WHEN** the release command succeeds
- **THEN** the published feed lists the new version, and the listed address returns the zip that was signed

#### Scenario: Feed cannot be signed
- **WHEN** the update signing key is not available on the release machine
- **THEN** the command fails before it creates a tag or a GitHub release

#### Scenario: Feed cannot be published
- **WHEN** the GitHub release exists and publication of the feed fails
- **THEN** the command fails and tells the maintainer how to publish the feed, and installed apps continue to see the previous feed

### Requirement: Build numbers increase
The release command MUST fail before it builds if the build number of the new release is not higher than every build number in the published feed.

#### Scenario: Build number is not higher
- **WHEN** the new build number is equal to or lower than a build number in the published feed
- **THEN** the command fails before it builds and states both numbers

#### Scenario: First release with a feed
- **WHEN** the published feed lists no version
- **THEN** the check passes

### Requirement: Names and paths stay stable
Each release zip SHALL contain only `askkey.app` at its top level, with the command line tool at `askkey.app/Contents/MacOS/askkey`. The displayed version of the app SHALL equal the version in the release tag and in the zip name, without a build number.

#### Scenario: Command link after an update
- **WHEN** a link leads to `/Applications/askkey.app/Contents/MacOS/askkey` and a new release replaces the app
- **THEN** the link starts the new version

#### Scenario: Version comparison by Homebrew
- **WHEN** a cask that declares self-updates has the same version as the installed app, because the app updated itself
- **THEN** `brew upgrade` does not install the app again

### Requirement: Every program in the app is signed by the same team
Every program and library in the released app SHALL have the Developer ID signature of the askkey team, the hardened runtime, and a secure timestamp. Only the main program SHALL have the keychain access group.

#### Scenario: Inspecting the updater programs
- **WHEN** the signatures of the updater programs in the released app are inspected
- **THEN** they name the askkey team, and their entitlements contain no keychain access group

### Requirement: The release publishes a Homebrew cask
The release command SHALL update the `askkey` cask in `natesilva/homebrew-tap` with the new version and the SHA-256 of the release zip after it publishes the signed update feed. Before it creates the GitHub release, the command SHALL verify that the cask update can be prepared. A cask publication failure SHALL give the maintainer a command to publish the cask again.

#### Scenario: Successful release
- **WHEN** the release command succeeds
- **THEN** the `askkey` cask in `natesilva/homebrew-tap` lists the new version and the SHA-256 of the published release zip

#### Scenario: Cask update cannot be prepared
- **WHEN** the tap does not have an `askkey` cask or the cask cannot be updated on the release machine
- **THEN** the command fails before it creates a tag or a GitHub release

#### Scenario: Cask cannot be published
- **WHEN** the GitHub release and the signed update feed exist and publication of the cask fails
- **THEN** the command fails and tells the maintainer how to publish the cask, and the published feed stays available

### Requirement: The cask installs the app and command links
The `askkey` cask SHALL install `askkey.app`, link `askkey` and `ak` in Homebrew's bin folder, require macOS 15, use the signed update feed for livecheck, and declare that the app updates itself.

#### Scenario: Fresh install
- **WHEN** the person installs `natesilva/tap/askkey` with Homebrew
- **THEN** `askkey.app` is in the Applications folder and the `askkey` and `ak` commands run the command line tool in the app

#### Scenario: Homebrew upgrade
- **WHEN** the cask lists a version newer than the installed app and the person upgrades with Homebrew
- **THEN** the app and both command links lead to the new version

#### Scenario: Homebrew uninstall
- **WHEN** the person removes the cask with Homebrew
- **THEN** Homebrew removes the app and the command links it created

### Requirement: Release from a published source tree
The release command MUST refuse to start a build unless the working tree is clean and `HEAD` equals the tip of `origin/main`.

#### Scenario: Uncommitted changes
- **WHEN** the working tree has uncommitted or untracked changes
- **THEN** the command fails before it builds and states the reason

#### Scenario: Unpushed commit
- **WHEN** `HEAD` differs from `origin/main`
- **THEN** the command fails before it builds and states the reason

### Requirement: One release per version
The release command MUST fail before it builds if a tag `v<version>` exists locally or on the remote, or if `gh` is not authenticated.

#### Scenario: Version already released
- **WHEN** the tag `v<version>` exists on the remote
- **THEN** the command fails before it builds and tells the user to raise the version

### Requirement: Publish a GitHub release
After the notarized zip exists, the release command SHALL create the GitHub release `v<version>` at the built commit, attach the zip, and generate the release notes.

#### Scenario: Successful publication
- **WHEN** notarization and verification succeed
- **THEN** the repository has a release `v<version>` whose assets include `askkey-<version>.zip`

#### Scenario: Failure before publication
- **WHEN** a test, the signature check, or notarization fails
- **THEN** no tag and no GitHub release are created

### Requirement: Release procedure is documented
The repository SHALL document the prerequisites, the steps, and the verification of a release.

#### Scenario: Reading the procedure
- **WHEN** a maintainer opens `docs/RELEASING.md`
- **THEN** it lists the required credentials, the version bump, the release command, and how to verify the published zip
