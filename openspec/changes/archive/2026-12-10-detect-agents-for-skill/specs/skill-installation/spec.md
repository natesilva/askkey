# Spec Delta

## ADDED Requirements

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

## MODIFIED Requirements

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
