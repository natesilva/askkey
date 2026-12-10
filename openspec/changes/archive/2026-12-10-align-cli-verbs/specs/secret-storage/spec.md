# Spec Delta

## ADDED Requirements

### Requirement: Storing fails without protection
`askkey set` MUST fail and store nothing if it cannot attach the protection that the standard macOS user presence check requires.

#### Scenario: Protection cannot be attached
- **WHEN** the user sets a secret and the system refuses the access control
- **THEN** askkey fails with status 69 and stores nothing

### Requirement: Storing a secret
`askkey set NAME` SHALL read the value from a hidden terminal prompt, or from standard input when it is not a terminal. It MUST NOT accept the value as a command-line argument. One trailing newline is removed. An empty value is rejected with status 64. At the prompt, the value MUST be typed twice, and two different entries are rejected with status 64. When NAME does not exist, askkey SHALL store the secret. When NAME exists, askkey SHALL replace the value of the secret after approval.

#### Scenario: Typing mistake
- **WHEN** the two entries at the prompt differ
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Value from a pipe to a new name
- **WHEN** the user pipes a value into `askkey set token` for a name that does not exist
- **THEN** askkey stores the secret without its trailing newline and shows no dialog

#### Scenario: Value from a pipe to an existing name
- **WHEN** the user pipes a value into `askkey set token` for a name that exists
- **THEN** askkey replaces the value after the approval dialog

## MODIFIED Requirements

### Requirement: A secret value is single-line text
Every store and replace, from the command line or the window, SHALL accept only a value that is valid UTF-8, without a NUL character and without a character that Unicode counts as a line break. A value that breaks this rule SHALL be rejected before any keychain item changes and before it shows any approval dialog. The command line fails with status 64, and the window says that the value must be single-line text.

#### Scenario: Line break rejected
- **WHEN** the user pipes text that contains a line break after its one trailing newline into `askkey set token`
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: NUL byte rejected
- **WHEN** the user pipes a value that contains a NUL byte into `askkey set token`
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Not text rejected
- **WHEN** the user pipes bytes that are not valid UTF-8 into `askkey set token`
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Line separator rejected
- **WHEN** the user sets a value that contains a line or paragraph separator, such as U+2028
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Carriage return rejected
- **WHEN** the user pipes a value with Windows line endings that still contains carriage returns into `askkey set token`
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Validation before the value item changes
- **WHEN** `askkey set token` replaces an existing value with one that is not single-line text
- **THEN** askkey fails with status 64 before it shows any dialog, and the stored value does not change

### Requirement: Names are not confidential
Help text for `set` SHALL say that any process can see secret names, so a name must not contain secret data.

#### Scenario: Add help
- **WHEN** the user runs `askkey set --help`
- **THEN** the output says that names are not confidential

### Requirement: Replacing and deleting need the standard approval
`askkey set` when it replaces a value, and `askkey remove NAME`, SHALL require the standard macOS user presence approval. `rm` and `delete` are aliases of `remove`.

#### Scenario: Refused deletion
- **WHEN** the user refuses the dialog for `askkey remove token`
- **THEN** the secret remains

#### Scenario: Refused replacement
- **WHEN** the user refuses the dialog for `askkey set token` on an existing secret
- **THEN** the stored value does not change

### Requirement: Incomplete secrets stay visible
A secret whose value was not completely stored or removed SHALL still be listed and SHALL be deletable.

#### Scenario: Interrupted add
- **WHEN** a `set` is interrupted before the value is stored, and the user runs `askkey get` for the name
- **THEN** askkey fails with status 65, and `askkey remove` removes the name

### Requirement: Replacing a value keeps the value item
`askkey set NAME` when NAME exists, and Replace Value in the window, SHALL update the value item of the secret in place after the approval, and SHALL add the value item if it does not exist. The value item MUST NOT be deleted before the new value is stored.

#### Scenario: Replaced
- **WHEN** the user replaces the value of a secret and approves
- **THEN** the value item holds the new value

#### Scenario: Interrupted replace
- **WHEN** a replace stops before or after it updates the value item
- **THEN** the secret has a value: the old one or the new one

#### Scenario: Value missing
- **WHEN** the user replaces the value of a secret whose value macOS cannot find, and approves
- **THEN** askkey stores the new value

## REMOVED Requirements

### Requirement: Adding fails without protection
**Reason**: The storing command is renamed from `add` to `set`, so this whole requirement moves under its new name.
**Migration**: The replacement is the ADDED requirement "Storing fails without protection" in this delta; callers use `askkey set`.

### Requirement: Adding a secret
**Reason**: The storing command is renamed from `add` to `set` with upsert semantics, so this whole requirement moves under its new name.
**Migration**: The replacement is the ADDED requirement "Storing a secret" in this delta; a set on an existing name now replaces the value instead of failing with status 73, and the `--replace` flag is gone.
