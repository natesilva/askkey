# Spec Delta

## MODIFIED Requirements

### Requirement: Secret names are exact and unambiguous
A name SHALL match `[A-Za-z_][A-Za-z0-9_]*` and contain 1 to 128 characters. Every command MUST match a name exactly. No name or omitted name matches more than one secret.

#### Scenario: Invalid name
- **WHEN** the user gives an empty name, a name that starts with a digit, or a name that contains a character outside ASCII letters, digits, and `_`
- **THEN** askkey fails with status 64 before it shows a dialog

#### Scenario: Name with a separator
- **WHEN** the user gives `github-token` or `work/aws.key`
- **THEN** askkey fails with status 64 before it shows a dialog
