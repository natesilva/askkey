# Spec Delta

## ADDED Requirements

### Requirement: The detail pane shows the dates of a secret
The window SHALL show the creation date and the modification date of the selected secret in the detail pane. The sidebar rows SHALL show names only.

#### Scenario: Secret selected
- **WHEN** the user selects a secret
- **THEN** the detail pane shows its creation date and its modification date

#### Scenario: Date missing
- **WHEN** the keychain returns no creation date or no modification date for the selected secret
- **THEN** the detail pane omits that date

### Requirement: The list of secrets can be sorted
The window SHALL offer a sort control with the fields Name, Created, and Modified, each in ascending or descending order. The window SHALL remember the choice between launches.

#### Scenario: Sort by name
- **WHEN** the user sorts by name in ascending order
- **THEN** the sidebar lists the secrets from the first name to the last name

#### Scenario: Sort by modification date
- **WHEN** the user sorts by modified in descending order
- **THEN** the sidebar lists the secret with the latest modification date first

#### Scenario: Date missing
- **WHEN** the keychain returns no creation date for any secret
- **THEN** the sort control offers no Created field

#### Scenario: Remembered
- **WHEN** the user chooses a sort, quits the app, and opens it again
- **THEN** the same sort is in effect

### Requirement: A list sorted by date is grouped by time
When the list is sorted by a date, the window SHALL group the rows under the headings Today, Yesterday, This Week, and Earlier, and SHALL omit a heading with no rows. A list sorted by name SHALL have no headings.

#### Scenario: Sorted by modification date
- **WHEN** the user sorts by modified
- **THEN** the sidebar shows the time headings, each with the secrets that belong to it

#### Scenario: Sorted by name
- **WHEN** the user sorts by name
- **THEN** the sidebar shows one list without headings

## MODIFIED Requirements

### Requirement: The window lists secrets
The window SHALL show the name of every secret of its own build, in the order that the sort control sets. Listing SHALL NOT show an approval dialog or any value.

#### Scenario: Secrets exist
- **WHEN** the window opens and the store has secrets
- **THEN** the sidebar shows each name, and no approval dialog appears

#### Scenario: A secret of another build
- **WHEN** a secret exists only in the store of another build
- **THEN** the window does not list it

#### Scenario: Changed outside the window
- **WHEN** a secret is added or deleted while the window is open and the user returns to the window
- **THEN** the sidebar shows the current list
