# Spec Delta

## MODIFIED Requirements

### Requirement: The dialog describes the access
The dialog SHALL show, in this order: the operation, every secret name, and for `exec` the absolute program path and then the arguments. Only arguments are shortened, with a mark that says so. Bytes outside printable ASCII, and each space that follows a space, MUST be escaped. A program path with a `.` or `..` component MUST be resolved to its physical path first.

#### Scenario: Exec dialog
- **WHEN** the user runs `askkey exec --env GH_TOKEN=github-token -- gh pr create`
- **THEN** the dialog names `github-token`, then the absolute path of `gh`, then `pr create`

#### Scenario: Get dialog
- **WHEN** the user runs `askkey get github-token`
- **THEN** the dialog says that the value of `github-token` goes to the calling process

#### Scenario: Very long arguments
- **WHEN** the arguments are too long for the dialog
- **THEN** the names and path remain complete and the dialog shows that argument text was left out

#### Scenario: Names and path do not fit
- **WHEN** the secret names and program path alone exceed the dialog limit
- **THEN** askkey fails with status 64 without a dialog

#### Scenario: Direction override in an argument
- **WHEN** an argument contains a Unicode direction override character
- **THEN** the dialog shows it escaped

#### Scenario: Run of spaces in an argument
- **WHEN** an argument contains several spaces in a row
- **THEN** the dialog shows the first space and each further one as an escape

#### Scenario: Path with parent components
- **WHEN** the command is `/usr/bin/../../bin/ls`
- **THEN** the dialog shows `/bin/ls`, and askkey runs that path

## ADDED Requirements

### Requirement: Builds are identifiable
`askkey --version` SHALL print the version, and the app bundle SHALL carry the same version.

#### Scenario: Version
- **WHEN** the user runs `askkey --version`
- **THEN** askkey prints the version without a dialog
