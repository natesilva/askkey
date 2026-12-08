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
