# Spec Delta

## ADDED Requirements

### Requirement: Replacing a value keeps the value item
`askkey add --replace NAME` and Replace Value in the window SHALL update the value item of the secret in place after the approval, and SHALL add the value item if it does not exist. The value item MUST NOT be deleted before the new value is stored.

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
