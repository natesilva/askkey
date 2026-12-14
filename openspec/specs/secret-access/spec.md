# secret-access Specification

## Purpose

Defines how askkey releases a secret to a caller, so that no stored value is released without a user approval, and the dialog on the Mac names the secrets.

## Requirements

### Requirement: One approval for each invocation that releases a value
Every invocation that releases a value SHALL require a new approval. One approval covers all secrets that the invocation names. askkey MUST NOT cache or reuse an approval across invocations, and MUST NOT offer an option to do so.

#### Scenario: Two invocations
- **WHEN** the user runs `askkey get token` two times in sequence
- **THEN** the user sees a dialog each time

#### Scenario: Several secrets
- **WHEN** one `askkey run` names two secrets
- **THEN** the user sees one dialog that names both

### Requirement: All inputs are checked before the dialog
askkey SHALL check every secret name, option, and program before it shows a dialog.

#### Scenario: One unknown name of two
- **WHEN** a `run` names one existing secret and one unknown secret
- **THEN** askkey fails with status 66 without a dialog

### Requirement: The dialog describes the access
The dialog SHALL show, in this order: the operation, every secret name, and for `run` the absolute program path and then the arguments. Only arguments are shortened, with a mark that says so. Bytes outside printable ASCII, and each space that follows a space, MUST be escaped. The dialog SHALL show the absolute path as found, and the physical path with every symbolic link resolved when the two differ. The two paths SHALL be escaped as separate fields. `askkey run` SHALL start the absolute path as found, without link resolution, so that a program that depends on its link, such as a Python virtual environment, works. After approval, askkey SHALL resolve the path again and fail before it starts the program when the physical target changed.

#### Scenario: Exec dialog
- **WHEN** the user runs `askkey run --env GITHUB_TOKEN -- gh pr create`
- **THEN** the dialog names `GITHUB_TOKEN`, then the absolute path of `gh`, then `pr create`

#### Scenario: Layout
- **WHEN** any approval dialog appears
- **THEN** each secret name stands on its own line, and the period that the system adds does not follow an argument. It follows the secret name in the `get` dialog and a fixed sentence in every other dialog

#### Scenario: Get dialog
- **WHEN** the user runs `askkey get GITHUB_TOKEN`
- **THEN** the dialog names `GITHUB_TOKEN`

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

### Requirement: askkey is recognizable
The app SHALL have its own icon, which the system shows in the approval dialog and on Apple Watch.

#### Scenario: Dialog icon
- **WHEN** a dialog from the installed app appears
- **THEN** it shows the askkey icon and not a generic placeholder

### Requirement: Get writes one secret to standard output
`askkey get NAME` SHALL write the exact stored bytes to standard output after approval, and nothing else, except that one newline follows them when standard output is a terminal.

#### Scenario: Approved
- **WHEN** the user approves
- **THEN** standard output contains the value with no added newline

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

### Requirement: Dynamic loader variables are removed
The environment that `askkey run` gives to the program MUST NOT contain any variable that starts with `DYLD_`.

#### Scenario: Inherited loader variable
- **WHEN** a caller sets `DYLD_INSERT_LIBRARIES` and runs `askkey run`
- **THEN** the program does not receive that variable

### Requirement: Failures release nothing
On any failure, askkey SHALL release no value, run no program, write a message that starts with `askkey:` to standard error, and exit with: 64 invalid input, 65 secret no longer readable, 66 unknown name, 69 approval not possible, 75 time limit, 77 refused, 1 other.

#### Scenario: Refused
- **WHEN** the user cancels the dialog
- **THEN** askkey exits with status 77

#### Scenario: No answer
- **WHEN** the user does not answer within 60 seconds
- **THEN** askkey removes the dialog and exits with status 75

#### Scenario: Dialog not possible
- **WHEN** the system reports that it cannot show the dialog
- **THEN** askkey exits with status 69 without waiting

### Requirement: The installed tool resists code injection
A release build SHALL use the hardened runtime and MUST NOT be debuggable by other processes. It MUST NOT have entitlements that allow loader environment variables or disable library validation.

#### Scenario: Library injection into askkey
- **WHEN** a process runs askkey with `DYLD_INSERT_LIBRARIES`
- **THEN** the library does not load

### Requirement: Other builds cannot reach release secrets
Development and prototype builds MUST NOT be signed with the access group of the release build.

#### Scenario: Development build
- **WHEN** a development build lists secrets
- **THEN** it does not show secrets of the release build

#### Scenario: Wrong build settings
- **WHEN** a development build is configured with the release access group
- **THEN** the build fails

### Requirement: Builds are identifiable
`askkey --version` SHALL print the version, and the app bundle SHALL carry the same version.

#### Scenario: Version
- **WHEN** the user runs `askkey --version`
- **THEN** askkey prints the version without a dialog

### Requirement: The window dialog describes the access
For a value that the window shows or copies, the dialog SHALL name the secret on its own line and SHALL say that the value appears in the askkey window or on the clipboard.

#### Scenario: Show or copy
- **WHEN** the user asks the window to show or copy `GITHUB_TOKEN`
- **THEN** the dialog names `GITHUB_TOKEN` and says that the value appears in the askkey window or on the clipboard

#### Scenario: Layout
- **WHEN** a window approval dialog appears
- **THEN** the secret name stands on its own line, and the period that the system adds follows a fixed sentence, not the name
