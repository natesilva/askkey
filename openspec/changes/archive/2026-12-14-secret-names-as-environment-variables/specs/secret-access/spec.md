# Spec Delta

## MODIFIED Requirements

### Requirement: Run gives secrets to a child program
`askkey run` SHALL accept one or more `--env NAME` options and a command. Each `NAME` is both the secret name and the variable name. After approval, it SHALL run the absolute path as found, with the variables set. The exit status and standard streams MUST be those of the program. askkey MUST NOT print the values.

#### Scenario: Approved
- **WHEN** the user runs `askkey run --env GITHUB_TOKEN -- gh pr status` and approves
- **THEN** the program runs with `GITHUB_TOKEN` set, and askkey adds no output

#### Scenario: Program not found
- **WHEN** the command does not resolve to an executable
- **THEN** askkey fails with status 64 without a dialog

### Requirement: Variable names are restricted
The `NAME` in `--env NAME` MUST be a valid secret name. It MUST NOT start with `DYLD_`. A name that is given more than once names one secret and appears once in the approval dialog.

#### Scenario: Loader variable as VAR
- **WHEN** a caller runs `askkey run --env DYLD_INSERT_LIBRARIES -- gh`
- **THEN** askkey fails with status 64 without a dialog

#### Scenario: Name that is not an environment variable name
- **WHEN** a caller runs `askkey run --env github-token -- gh`
- **THEN** askkey fails with status 64 without a dialog

#### Scenario: Same name twice
- **WHEN** a caller runs `askkey run --env GITHUB_TOKEN --env GITHUB_TOKEN -- gh`
- **THEN** the dialog names `GITHUB_TOKEN` once, and the program receives one variable

### Requirement: The dialog describes the access
The dialog SHALL show, in this order: the operation, every secret name, and for `run` the absolute program path and then the arguments. Only arguments are shortened, with a mark that says so. Bytes outside printable ASCII, and each space that follows a space, MUST be escaped. The dialog SHALL show the absolute path as found, and the physical path with every symbolic link resolved when the two differ. The two paths SHALL be escaped as separate fields. `askkey run` SHALL start the absolute path as found, without link resolution, so that a program that depends on its link, such as a Python virtual environment, works. After approval, askkey SHALL resolve the path again and fail before it starts the program when the physical target changed.

#### Scenario: Exec dialog
- **WHEN** the user runs `askkey run --env GITHUB_TOKEN -- gh pr create`
- **THEN** the dialog names `GITHUB_TOKEN`, then the absolute path of `gh`, then `pr create`

#### Scenario: Layout
- **WHEN** any approval dialog appears
- **THEN** each secret name stands on its own line, and the period that the system adds follows a fixed sentence, not a name or an argument

#### Scenario: Get dialog
- **WHEN** the user runs `askkey get GITHUB_TOKEN`
- **THEN** the dialog names `GITHUB_TOKEN` and says that the calling program receives the value

#### Scenario: Set dialog when the value is replaced
- **WHEN** the user sets a value for a secret name that exists
- **THEN** the dialog names the secret and says that the value is replaced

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
- **THEN** the dialog shows `/bin/ls`, and askkey runs the command path

#### Scenario: Path with a symbolic link
- **WHEN** the command is a symbolic link to `/bin/ls`
- **THEN** the dialog shows the link and `/bin/ls`, and askkey runs the link

#### Scenario: Link target changes after approval
- **WHEN** the physical target of the command path changes after approval
- **THEN** askkey fails and does not run the program

### Requirement: The window dialog describes the access
For a value that the window shows or copies, the dialog SHALL name the secret on its own line and SHALL say that the value appears in the askkey window or on the clipboard.

#### Scenario: Show or copy
- **WHEN** the user asks the window to show or copy `GITHUB_TOKEN`
- **THEN** the dialog names `GITHUB_TOKEN` and says that the value appears in the askkey window or on the clipboard

#### Scenario: Layout
- **WHEN** a window approval dialog appears
- **THEN** the secret name stands on its own line, and the period that the system adds follows a fixed sentence, not the name
