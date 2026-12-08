# Spec Delta

## MODIFIED Requirements

### Requirement: Adding a secret
`askkey add NAME` SHALL read the value from a hidden terminal prompt, or from standard input when it is not a terminal. It MUST NOT accept the value as a command-line argument. One trailing newline is removed. An empty value is rejected with status 64.

#### Scenario: Value from a pipe
- **WHEN** the user pipes a value into `askkey add token`
- **THEN** askkey stores the value without its trailing newline and shows no dialog

#### Scenario: Name already exists
- **WHEN** the user adds a name that exists, without `--replace`
- **THEN** askkey fails with status 73, states the policy of the existing secret, says to delete it if the user did not add it, and the stored value does not change

### Requirement: Replacing and deleting need approval
`askkey add --replace NAME` and `askkey rm NAME` SHALL require user approval that satisfies the policy of the secret. Deletion of a biometry-only secret instead accepts any enrolled fingerprint, and no password.

#### Scenario: Refused deletion
- **WHEN** the user refuses the dialog for `askkey rm token`
- **THEN** the secret remains

#### Scenario: Deletion after fingerprints changed
- **WHEN** the user deletes an unreadable biometry-only secret and approves with an enrolled fingerprint
- **THEN** askkey no longer lists the name, although macOS can keep the old, unreadable item

## ADDED Requirements

### Requirement: An unrecognized entry affects only itself
A secret whose stored policy askkey does not recognize SHALL be listed as `unknown` and SHALL be deletable with the approval of the default policy. Reading or replacing it MUST fail with status 65. Other secrets MUST NOT be affected.

#### Scenario: One unrecognized entry
- **WHEN** one entry has an unrecognized policy and the user reads a different secret
- **THEN** the read works as usual
