# cli-installation Specification

## Purpose

Defines what askkey.app does when a user opens it, and how it puts the command line tool on the user's PATH.

## Requirements

### Requirement: Opening the app shows a window
Opening `askkey.app` SHALL show a window. Running the command line tool MUST NOT open a window, also without arguments.

#### Scenario: Opened in Finder
- **WHEN** the user opens `askkey.app`
- **THEN** a window appears that shows whether the command line tool is installed

#### Scenario: Command without arguments
- **WHEN** a shell or an agent runs `askkey` without arguments
- **THEN** it prints help and opens no window

### Requirement: Install the command line tool
The window SHALL offer to create the links `askkey` and `ak` to the program in the app, in the first of `~/.local/bin` and `~/bin` that is on the user's shell `PATH`, or else in `/usr/local/bin`. It MUST NOT change shell configuration.

#### Scenario: User folder on the PATH
- **WHEN** `~/.local/bin` is on the `PATH` and the user selects the install button
- **THEN** both commands work in a new shell, without a password prompt

#### Scenario: No user folder on the PATH
- **WHEN** neither user folder is on the `PATH`, or the `PATH` cannot be determined, and the user installs and gives administrator approval
- **THEN** the links are created in `/usr/local/bin`

#### Scenario: Approval canceled
- **WHEN** the user cancels the administrator prompt
- **THEN** nothing changes

### Requirement: Links point to an installed app
The app MUST offer installation only when it is a release app at `/Applications/askkey.app` or `~/Applications/askkey.app`, and otherwise SHALL say what to do. Installation in `/usr/local/bin` MUST be offered only from `/Applications/askkey.app`.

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
