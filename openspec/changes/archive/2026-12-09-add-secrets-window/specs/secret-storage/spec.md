# Spec Delta

## ADDED Requirements

### Requirement: Adding fails without protection
`askkey add` MUST fail and store nothing if it cannot attach the protection that the standard macOS user presence check requires.

#### Scenario: Protection cannot be attached
- **WHEN** the user adds a secret and the system refuses the access control
- **THEN** askkey fails with status 69 and stores nothing

### Requirement: Replacing and deleting need the standard approval
`askkey add --replace NAME` and `askkey remove NAME` SHALL require the standard macOS user presence approval. `rm` is an alias of `remove`.

#### Scenario: Refused deletion
- **WHEN** the user refuses the dialog for `askkey remove token`
- **THEN** the secret remains

## REMOVED Requirements

### Requirement: Protection policy for each secret
**Reason**: askkey delegates approval to the standard macOS user presence check, so a second policy is not needed.
**Migration**: None. The app has never been released, so no secret was stored with `--biometry-only`.

### Requirement: Replacement keeps the policy
**Reason**: A secret has no policy.
**Migration**: None. `askkey add --replace NAME` replaces the value.

### Requirement: An unrecognized entry affects only itself
**Reason**: The store keeps no policy, so there is no unrecognized entry.
**Migration**: None.

### Requirement: No unprotected secrets
**Reason**: The requirement has a scenario for biometry-only, and a secret no longer has a policy. The behavior that remains is stated as "Adding fails without protection".
**Migration**: None.

### Requirement: Replacing and deleting need approval
**Reason**: The requirement has a scenario for a deletion after the fingerprints changed, and a secret no longer has a policy. The behavior that remains is stated as "Replacing and deleting need the standard approval".
**Migration**: None.

## MODIFIED Requirements

### Requirement: Adding a secret
`askkey add NAME` SHALL read the value from a hidden terminal prompt, or from standard input when it is not a terminal. It MUST NOT accept the value as a command-line argument. One trailing newline is removed. An empty value is rejected with status 64. At the prompt, the value MUST be typed twice, and two different entries are rejected with status 64.

#### Scenario: Typing mistake
- **WHEN** the two entries at the prompt differ
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Value from a pipe
- **WHEN** the user pipes a value into `askkey add token`
- **THEN** askkey stores the secret without its trailing newline and shows no dialog

#### Scenario: Name already exists
- **WHEN** the user adds a name that exists, without `--replace`
- **THEN** askkey fails with status 73, says to delete it if the user did not add it, and the stored value does not change

### Requirement: Listing secrets
`askkey list` SHALL print the name of each secret that askkey stored, one per line, sorted by name. It MUST NOT show a dialog or print any value. `ls` is an alias of `list`.

#### Scenario: List
- **WHEN** the user runs `askkey list`
- **THEN** askkey prints the names without a dialog
