# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

### Requirement: Homebrew command links are recognized
The Setup page SHALL treat `askkey` and `ak` as installed when a link in a Homebrew bin folder resolves to the app's command line program. It SHALL name the Homebrew folder and MUST NOT offer to create a missing link in `~/.local/bin` for that command. It SHALL still offer to repair a link in `~/.local/bin` that leads to another copy of the app. The app MUST NOT change files in Homebrew's bin folders.

#### Scenario: Commands installed by Homebrew
- **WHEN** Homebrew installed the app and created `askkey` and `ak` in `/opt/homebrew/bin` or `/usr/local/bin`, and `~/.local/bin` has no links for them
- **THEN** the Setup page shows both commands as installed, names the folder, and shows no install button for them

#### Scenario: Homebrew link does not lead to this app
- **WHEN** a link or file named `askkey` in a Homebrew bin folder does not resolve to this app's command line program
- **THEN** the Setup page does not count that name as installed, and the app does not change the link or file
