# skill-installation Specification

## Purpose

Defines the skill file in the app, and how the app window installs it for AI agents.

## Requirements

### Requirement: The app contains the skill
The app bundle SHALL contain `Contents/Resources/skills/askkey/SKILL.md` and `askkey --skill` SHALL print the content of that file. The code signature of the app MUST cover the file.

#### Scenario: Built app
- **WHEN** the app is built
- **THEN** the output of `askkey --skill`, also through the command link, equals the file and signature verification succeeds

### Requirement: Detect agents by their directories
The window SHALL treat a destination as detected if at least one of its directories exists in the home folder: Claude Code (`~/.claude`), "Codex, OpenCode, Pi" (`~/.codex`, `~/.config/opencode`, `~/.pi`, `~/.agents`), Hermes Agent (`~/.hermes`).

#### Scenario: Shared folder does not exist yet
- **WHEN** `~/.codex` exists and `~/.agents` does not exist
- **THEN** "Codex, OpenCode, Pi" is detected

#### Scenario: Agent is not there
- **WHEN** `~/.hermes` does not exist
- **THEN** the Hermes Agent row shows "Not detected" and has no switch

#### Scenario: A file has the name of the directory
- **WHEN** `~/.claude` is a file
- **THEN** Claude Code is not detected

### Requirement: Choose agents in the window
The window SHALL list these destinations with their skill folders: Claude Code (`~/.claude/skills`), "Codex, OpenCode, Pi" (`~/.agents/skills`), and Hermes Agent (`~/.hermes/skills`). The window SHALL let the user select any combination of the detected destinations. No destination SHALL be selected by default.

#### Scenario: One agent
- **WHEN** the user selects only Claude Code and installs
- **THEN** only `~/.claude/skills/askkey` is created

#### Scenario: Skill folder is shown
- **WHEN** the window shows the destinations
- **THEN** each row, detected or not, shows its skill folder

### Requirement: Install the skill as a link
For each selected destination, the app SHALL create the link `askkey` in the skill folder to the skill folder in the app, and SHALL create missing parent folders. A failure for one destination MUST NOT stop the others.

#### Scenario: Folder does not exist
- **WHEN** `~/.hermes` exists, `~/.hermes/skills` does not exist, and the user installs for Hermes Agent
- **THEN** the folder and the link are created

#### Scenario: App update
- **WHEN** a newer app replaces the app at the same path
- **THEN** the installed skill has the new content without another installation

### Requirement: Installation state is shown
The window SHALL show each destination that already gives the skill of this app as installed. It SHALL let the user install again over a link to the skill of another `askkey.app`.

#### Scenario: Already installed
- **WHEN** `~/.agents/skills/askkey` leads to the skill folder of this app, directly or through other links
- **THEN** the window shows that destination as installed

#### Scenario: App was moved
- **WHEN** the link points to the skill folder of an `askkey.app` at another path and the user installs
- **THEN** the link points to the skill folder of this app

### Requirement: Other files are not replaced for the skill
The app MUST NOT change anything at `<skill folder>/askkey` unless it is a link to the skill folder of an `askkey.app`. The window SHALL say that it is not changed.

#### Scenario: User has an own folder
- **WHEN** `~/.claude/skills/askkey` is a folder
- **THEN** Claude Code cannot be selected and the folder is not changed

### Requirement: Skill installation needs an installed app
The app MUST offer skill installation only when it is a release app at `/Applications/askkey.app` or `~/Applications/askkey.app`. Otherwise the window SHALL show a message that asks the user to move the app to the Applications folder to install agent skills.

#### Scenario: Opened from the Downloads folder
- **WHEN** the user opens the app from `~/Downloads`
- **THEN** the window shows the message and no skill choices
