# Spec Delta

## ADDED Requirements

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
