# secret-storage Specification

## Purpose

Defines how askkey stores, protects, names, lists, replaces, and deletes secrets on the user's Mac.

## Requirements

### Requirement: Secrets are protected by macOS
Each secret SHALL be stored so that macOS itself requires user presence before it releases the value. Programs outside askkey's access group MUST NOT be able to read the value. Secrets MUST NOT sync to other devices.

#### Scenario: Another signed program tries to read a secret
- **WHEN** a signed program with a different access group queries a secret that askkey stored
- **THEN** the program does not find the item

### Requirement: No unprotected secrets
`askkey add` MUST fail and store nothing if it cannot attach the protection that the selected policy requires.

#### Scenario: Biometry-only without enrolled biometry
- **WHEN** the user adds a `--biometry-only` secret on a Mac with no enrolled biometry
- **THEN** askkey fails with status 69 and stores nothing

### Requirement: Protection policy for each secret
A secret SHALL have one policy. The default accepts what the standard macOS user presence check accepts: Touch ID, the login password, or Apple Watch if the user enabled it. `--biometry-only` accepts only biometry that was enrolled when the secret was added.

#### Scenario: Default policy without Touch ID
- **WHEN** the user reads a default secret and Touch ID is not available
- **THEN** the dialog accepts the login password

#### Scenario: Default policy on a Mac with no enrolled fingerprint
- **WHEN** the user adds a default secret on a Mac with no enrolled fingerprint
- **THEN** askkey stores it

#### Scenario: Default policy with Apple Watch
- **WHEN** the user has enabled Apple Watch approval in macOS and reads a default secret
- **THEN** the watch can approve

#### Scenario: Biometry-only secret and Apple Watch
- **WHEN** the user reads a `--biometry-only` secret
- **THEN** the watch cannot approve

#### Scenario: Biometry-only secret without Touch ID
- **WHEN** the user reads a biometry-only secret and Touch ID is not available
- **THEN** askkey fails and does not offer a password

#### Scenario: Enrolled fingerprints change
- **WHEN** the user reads a biometry-only secret after the enrolled fingerprints changed
- **THEN** askkey fails with status 65 and says to delete and add the secret again

### Requirement: Adding a secret
`askkey add NAME` SHALL read the value from a hidden terminal prompt, or from standard input when it is not a terminal. It MUST NOT accept the value as a command-line argument. One trailing newline is removed. An empty value is rejected with status 64. At the prompt, the value MUST be typed twice, and two different entries are rejected with status 64.

#### Scenario: Typing mistake
- **WHEN** the two entries at the prompt differ
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Value from a pipe
- **WHEN** the user pipes a value into `askkey add token`
- **THEN** askkey stores the value without its trailing newline and shows no dialog

#### Scenario: Name already exists
- **WHEN** the user adds a name that exists, without `--replace`
- **THEN** askkey fails with status 73, states the policy of the existing secret, says to delete it if the user did not add it, and the stored value does not change

### Requirement: Secret names are exact and unambiguous
A name SHALL contain 1 to 128 characters from ASCII letters, digits, `.`, `_`, `/`, and `-`, and MUST NOT start with `-`. Every command MUST match a name exactly. No name or omitted name matches more than one secret.

#### Scenario: Invalid name
- **WHEN** the user gives an empty name or a name that contains a quote, space, newline, or non-ASCII character
- **THEN** askkey fails with status 64 before it shows a dialog

### Requirement: Names are not confidential
Help text for `add` SHALL say that any process can see secret names, so a name must not contain secret data.

#### Scenario: Add help
- **WHEN** the user runs `askkey add --help`
- **THEN** the output says that names are not confidential

### Requirement: Replacing and deleting need approval
`askkey add --replace NAME` and `askkey remove NAME` SHALL require user approval that satisfies the policy of the secret. Deletion of a biometry-only secret instead accepts any enrolled fingerprint, and no password. `rm` is an alias of `remove`.

#### Scenario: Refused deletion
- **WHEN** the user refuses the dialog for `askkey remove token`
- **THEN** the secret remains

#### Scenario: Deletion after fingerprints changed
- **WHEN** the user deletes an unreadable biometry-only secret and approves with an enrolled fingerprint
- **THEN** askkey no longer lists the name, although macOS can keep the old, unreadable item

### Requirement: Replacement keeps the policy
A replaced secret SHALL keep its policy. `--replace` MUST NOT be combined with a policy option, and it requires an existing name.

#### Scenario: Replace a biometry-only secret
- **WHEN** the user replaces a biometry-only secret
- **THEN** the new value is also biometry-only

#### Scenario: Replace with a policy option
- **WHEN** the user runs `askkey add --replace --biometry-only token`
- **THEN** askkey fails with status 64 and nothing changes

### Requirement: Listing secrets
`askkey list` SHALL print the name and policy of each secret that askkey stored, in columns under the header `NAME` and `APPROVAL`. It MUST NOT show a dialog or print any value. `ls` is an alias of `list`.

#### Scenario: List
- **WHEN** the user runs `askkey list`
- **THEN** askkey prints names and policies without a dialog

### Requirement: Incomplete secrets stay visible
A secret whose value was not completely stored or removed SHALL still be listed and SHALL be deletable.

#### Scenario: Interrupted add
- **WHEN** an `add` is interrupted before the value is stored, and the user runs `askkey get` for the name
- **THEN** askkey fails with status 65, and `askkey remove` removes the name

### Requirement: An unrecognized entry affects only itself
A secret whose stored policy askkey does not recognize SHALL be listed as `unknown` and SHALL be deletable with the approval of the default policy. Reading or replacing it MUST fail with status 65. Other secrets MUST NOT be affected.

#### Scenario: One unrecognized entry
- **WHEN** one entry has an unrecognized policy and the user reads a different secret
- **THEN** the read works as usual
