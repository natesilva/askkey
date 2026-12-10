# Spec Delta

## ADDED Requirements

### Requirement: A secret value is single-line text
Every add and replace, from the command line or the window, SHALL accept only a value that is valid UTF-8, without a NUL character and without a character that Unicode counts as a line break. A value that breaks this rule SHALL be rejected before any keychain item changes and before it shows any approval dialog. The command line fails with status 64, and the window says that the value must be single-line text.

#### Scenario: Line break rejected
- **WHEN** the user pipes text that contains a line break after its one trailing newline into `askkey add token`
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: NUL byte rejected
- **WHEN** the user pipes a value that contains a NUL byte into `askkey add token`
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Not text rejected
- **WHEN** the user pipes bytes that are not valid UTF-8 into `askkey add token`
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Line separator rejected
- **WHEN** the user adds a value that contains a line or paragraph separator, such as U+2028
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Carriage return rejected
- **WHEN** the user pipes a value with Windows line endings that still contains carriage returns into `askkey add token`
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Validation before the value item changes
- **WHEN** `askkey add --replace token` is given a value that is not single-line text
- **THEN** askkey fails with status 64 before it shows any dialog, and the stored value does not change
