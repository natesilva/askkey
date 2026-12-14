# Spec Delta

## MODIFIED Requirements

### Requirement: The window adds a secret
The window SHALL offer a form with a name and a value. The value field SHALL hide what the user types, and a control SHALL show the typed value. A value that is not valid UTF-8 text or that contains a line break or a NUL character SHALL be rejected: the window says that the value must be single-line text, and stores nothing. Adding SHALL NOT show an approval dialog.

#### Scenario: Added
- **WHEN** the user enters a valid unused name and a non-empty value, and saves
- **THEN** the window stores the secret and lists the name, and no approval dialog appears

#### Scenario: Invalid name
- **WHEN** the user saves a name that is empty, starts with a digit, or contains a character outside ASCII letters, digits, and `_`
- **THEN** the window says why the name is invalid, and stores nothing

#### Scenario: Name with a separator
- **WHEN** the user saves a name that contains `.`, `/`, or `-`
- **THEN** the window says why the name is invalid, and stores nothing

#### Scenario: Name exists
- **WHEN** the user saves a name that already exists
- **THEN** the window says that the name exists, and the stored value does not change

#### Scenario: Empty value
- **WHEN** the user saves with an empty value
- **THEN** the window says that the value is empty, and stores nothing

#### Scenario: Multi-line value
- **WHEN** the user pastes text with line breaks into the value field
- **THEN** the field keeps one line, and the form says that line breaks are not kept

#### Scenario: Value that is not single-line text
- **WHEN** the user saves a value that contains a line break or a NUL character
- **THEN** the window says that the value must be single-line text, and stores nothing
