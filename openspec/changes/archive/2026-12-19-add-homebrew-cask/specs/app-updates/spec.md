# Spec Delta

## ADDED Requirements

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
