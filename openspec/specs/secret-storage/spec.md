# secret-storage Specification

## Purpose

Defines how askkey stores, protects, names, lists, replaces, and deletes secrets on the user's Mac.

## Requirements

### Requirement: Secrets are protected by macOS
Each secret SHALL be stored so that macOS itself requires user presence before it releases the value. Programs outside askkey's access group MUST NOT be able to read the value. Secrets MUST NOT sync to other devices. The export file that the user asks for under the `secret-backup` capability is the one exception: a value leaves the keychain only inside a sealed, passphrase-encrypted disk image, askkey creates the file so that other users of the Mac cannot read it, and the stored keychain items MUST NOT become synchronizable. Stored secrets keep every guarantee in this requirement.

#### Scenario: Another signed program tries to read a secret
- **WHEN** a signed program with a different access group queries a secret that askkey stored
- **THEN** the program does not find the item

#### Scenario: Export file is the only read outside the access group
- **WHEN** another program reads an askkey export file
- **THEN** it sees only the sealed image bytes, and opening the values requires the export passphrase that the user typed at export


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

### Requirement: Secret names are exact and unambiguous
A name SHALL match `[A-Za-z_][A-Za-z0-9_]*` and contain 1 to 128 characters. Every command MUST match a name exactly. No name or omitted name matches more than one secret.

#### Scenario: Invalid name
- **WHEN** the user gives an empty name, a name that starts with a digit, or a name that contains a character outside ASCII letters, digits, and `_`
- **THEN** askkey fails with status 64 before it shows a dialog

#### Scenario: Name with a separator
- **WHEN** the user gives `github-token` or `work/aws.key`
- **THEN** askkey fails with status 64 before it shows a dialog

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

### Requirement: Listing secrets
`askkey list` SHALL print the name of each secret that askkey stored, one per line, sorted by name. It MUST NOT show a dialog or print any value. `ls` is an alias of `list`.

#### Scenario: List
- **WHEN** the user runs `askkey list`
- **THEN** askkey prints the names without a dialog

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

### Requirement: Replacing a value records the time
When a value is replaced, askkey SHALL update the index item of the secret after it stores the new value, so that the modification date of the index item is the time of the replacement. A failure to update the index item SHALL NOT fail the replacement.

#### Scenario: Modification date
- **WHEN** the user replaces the value of a secret and approves
- **THEN** the modification date of its index item is the time of the replacement, and the creation date does not change

#### Scenario: Index update fails
- **WHEN** the new value is stored and the index item cannot be updated
- **THEN** the replacement counts as done and the new value is stored
