# cli-installation Specification

## Purpose

Defines what askkey.app does when a user opens it, and how it puts the command line tool on the user's PATH.

## Requirements

### Requirement: The app and the command line have separate modes
The app bundle SHALL contain the program `askkey-app` and a command line link `askkey` to it. The entry point SHALL open the window for `askkey-app` and the command line for `askkey` and `ak`. Opening `askkey.app` SHALL show a window. Running the command line tool MUST NOT open a window, also without arguments.

#### Scenario: Opened in Finder
- **WHEN** the user opens `askkey.app`
- **THEN** a window appears that shows whether the command line tool is installed

#### Scenario: Command without arguments
- **WHEN** a shell or an agent runs `askkey` without arguments
- **THEN** it prints help and opens no window

### Requirement: Install the command line tool
The window SHALL offer to create the links `askkey` and `ak` in `~/.local/bin`. It MUST create that folder when it is missing and MUST NOT change shell configuration. The window SHALL tell the user to add `~/.local/bin` to `PATH` when necessary.

#### Scenario: Install in the user folder
- **WHEN** the user selects the install button
- **THEN** both commands work in a new shell when `~/.local/bin` is on the `PATH`, without a password prompt

#### Scenario: Missing folder
- **WHEN** `~/.local/bin` does not exist and the user selects the install button
- **THEN** askkey creates the folder and the links

### Requirement: Links point to an installed app
The app MUST offer installation only when it is a release app at `/Applications/askkey.app` or `~/Applications/askkey.app`, and otherwise SHALL say what to do.

#### Scenario: Opened from the Downloads folder
- **WHEN** the user opens the app from `~/Downloads`
- **THEN** the window says to move it to an Applications folder and offers no installation

### Requirement: Other files are not replaced
The app MUST NOT replace a file at a link path unless it is a link to the program of an `askkey.app`. The other name SHALL still be installed.

#### Scenario: Another program is called ak
- **WHEN** `ak` in the target folder belongs to another program and the user installs
- **THEN** `ak` is not changed, the window says so, and `askkey` is installed

### Requirement: The window gives no access to secrets
The window MUST NOT read, list, or change any secret.

#### Scenario: Opening the app
- **WHEN** the user opens the app and installs the command line tool
- **THEN** no approval dialog for a secret appears
