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
The window SHALL offer to create a link in `~/.local/bin` for each of `askkey` and `ak` that has no working link in a Homebrew bin folder or that has a link in `~/.local/bin` to another copy of the app. It MUST create that folder when it is missing and MUST NOT change shell configuration. The window SHALL tell the user to add `~/.local/bin` to `PATH` when necessary.

#### Scenario: Install in the user folder
- **WHEN** the user selects the install button
- **THEN** both commands work in a new shell when `~/.local/bin` is on the `PATH`, without a password prompt

#### Scenario: Missing folder
- **WHEN** `~/.local/bin` does not exist and the user selects the install button
- **THEN** askkey creates the folder and the links

#### Scenario: Stale link with a Homebrew command
- **WHEN** Homebrew provides `askkey` and `~/.local/bin/askkey` leads to another copy of the app
- **THEN** the window offers to repair the link, and the repaired link starts the installed app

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

### Requirement: Homebrew command links are recognized
The Setup page SHALL treat `askkey` and `ak` as installed when a link in a Homebrew bin folder resolves to the app's command line program. It SHALL name the Homebrew folder and MUST NOT offer to create a missing link in `~/.local/bin` for that command. It SHALL still offer to repair a link in `~/.local/bin` that leads to another copy of the app. The app MUST NOT change files in Homebrew's bin folders.

#### Scenario: Commands installed by Homebrew
- **WHEN** Homebrew installed the app and created `askkey` and `ak` in `/opt/homebrew/bin` or `/usr/local/bin`, and `~/.local/bin` has no links for them
- **THEN** the Setup page shows both commands as installed, names the folder, and shows no install button for them

#### Scenario: Homebrew link does not lead to this app
- **WHEN** a link or file named `askkey` in a Homebrew bin folder does not resolve to this app's command line program
- **THEN** the Setup page does not count that name as installed, and the app does not change the link or file
