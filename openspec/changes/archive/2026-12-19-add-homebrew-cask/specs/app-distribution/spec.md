# Spec Delta

## ADDED Requirements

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
