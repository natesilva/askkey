# Spec Delta

## ADDED Requirements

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
