# app-updates Specification

## Purpose

Defines how the askkey window finds, verifies, and installs a new version of askkey, what the person controls, and what the command line tool never does.

## Requirements

### Requirement: The window checks for updates automatically
While its window is open, a release build SHALL check for a new version at most once a day. Automatic checks SHALL be on by default, without a question to the person.

#### Scenario: Last check is more than a day ago
- **WHEN** the person opens the window, automatic checks are on, and the last check was more than a day ago
- **THEN** askkey checks for a new version

#### Scenario: Last check is recent
- **WHEN** the person opens the window less than a day after the last check
- **THEN** askkey does not check for a new version at launch

#### Scenario: No new version
- **WHEN** an automatic check finds no new version, or cannot reach the feed
- **THEN** askkey shows no dialog

### Requirement: The person can turn off automatic checks
The setup page of a release build SHALL show a switch for automatic checks. The choice SHALL stay in effect after the app is opened again and after an update.

#### Scenario: Switch turned off
- **WHEN** the person turns the switch off and opens the window again on a later day
- **THEN** askkey makes no network request

#### Scenario: Switch turned on again
- **WHEN** the person turns the switch on
- **THEN** automatic checks resume

### Requirement: The person can check on demand
The app menu of a release build SHALL offer "Check for Updates…", also when automatic checks are off. The command SHALL be disabled while a check cannot start.

#### Scenario: New version exists
- **WHEN** the person selects "Check for Updates…" and the feed lists a newer version
- **THEN** a dialog shows the new version and offers to install it

#### Scenario: Already current
- **WHEN** the person selects "Check for Updates…" and no newer version exists
- **THEN** a dialog says that askkey is up to date

### Requirement: The person approves an installation
askkey MUST NOT install an update without the approval of the person, unless the person selected automatic installation before.

#### Scenario: Default behavior
- **WHEN** an automatic check finds a new version and the person never selected automatic installation
- **THEN** askkey asks the person and installs nothing until they agree

#### Scenario: Update declined
- **WHEN** the person declines the update
- **THEN** the installed version stays in place and continues to work

### Requirement: Only signed updates are installed
askkey MUST verify the update feed and the update archive with the public key in the installed app. It MUST verify the archive before it unpacks it. It MUST NOT install an update that fails a check, an older version, or an installer package.

#### Scenario: Changed archive
- **WHEN** the downloaded archive differs from the archive that was signed
- **THEN** askkey does not unpack or install it, and the installed version stays in place

#### Scenario: Changed feed
- **WHEN** the feed has no valid signature
- **THEN** askkey installs nothing from it

#### Scenario: Older version in the feed
- **WHEN** the feed lists only versions that are not newer than the installed app
- **THEN** askkey offers no update

### Requirement: The command line tool does not update
The command line tool MUST NOT check for updates, make a network request, or run updater code. This applies to every command, also when an update is available.

#### Scenario: Secret used while an update is available
- **WHEN** a newer version exists and a script runs `askkey run` or `askkey get`
- **THEN** the command makes no network request, shows no update message, and runs no updater code

### Requirement: An update keeps the installation working
After an update, the stored secrets, the command links, and the agent skill links SHALL work without another step by the person. A command that waits for approval during the update MUST NOT release a secret without that approval.

#### Scenario: Command after an update
- **WHEN** the person installs an update and then runs `askkey get` for a secret that they stored before
- **THEN** the command runs the new version, shows the approval dialog, and writes the value after approval

#### Scenario: Update during an approval
- **WHEN** an update replaces the app while a command waits for approval
- **THEN** the command either completes after the approval or fails with an error, and it releases nothing without the approval

### Requirement: Checks send no personal data
An update check MUST NOT send a system profile, a secret name, or any other data about the person's use of askkey.

#### Scenario: Request content
- **WHEN** the window requests the update feed
- **THEN** the request contains only the feed address and standard request headers with the app name and version

### Requirement: The development build has no updater
A build without an update feed SHALL make no update checks and SHALL show no update controls.

#### Scenario: Development window
- **WHEN** a developer opens `askkey-dev.app`
- **THEN** the app menu has no "Check for Updates…", the setup page has no update switch, and no error appears

### Requirement: Homebrew installations keep Sparkle updates
A Homebrew installation SHALL keep the Sparkle update controls and automatic checks. A Sparkle update SHALL replace the app without removing or breaking the Homebrew-created command links.

#### Scenario: Check for updates from a Homebrew installation
- **WHEN** the person installed askkey with Homebrew and selects "Check for Updates…" while the feed lists a newer version
- **THEN** askkey offers to install the update, and after the update the `askkey` and `ak` commands start the new version

#### Scenario: Links after a Sparkle update
- **WHEN** Sparkle replaces an app installed with Homebrew
- **THEN** the Homebrew command links still resolve to the new app, and the Setup page still shows the commands as installed

#### Scenario: Homebrew installation after an upgrade
- **WHEN** the person upgrades the Homebrew cask and opens the window
- **THEN** the app menu still offers "Check for Updates…" and the Setup page still shows the automatic update switch
