# Proposal

## Why

A user must copy the output of `askkey --skill` into each agent's skill folder by hand, and the copy does not change when askkey changes. The app can do this installation, and a link keeps each agent current.

## What Changes

- The skill becomes the file `Resources/skills/askkey/SKILL.md` in the repository. The app bundle contains a copy of it.
- `askkey --skill` prints the file from the app bundle. `Skill.swift` is removed.
- The app window gets an "Agent skill" section with these choices:
  - Claude Code (`~/.claude/skills`)
  - Codex, OpenCode, Pi (`~/.agents/skills`)
  - Hermes Agent (`~/.hermes/skills`)
- For each selected choice, the app creates a link `<folder>/askkey` to the skill folder in the app.
- If the app is not in an Applications folder, the section shows a message that asks the user to move it, and offers no installation.
- The README describes the new installation method in place of the manual commands.

Not in scope: a command line subcommand, uninstall, agent detection, and custom locations such as `CLAUDE_CONFIG_DIR` or `HERMES_HOME`.

## Capabilities

### New Capabilities
- `skill-installation`: the skill file in the app bundle, and its installation for AI agents from the app window.

### Modified Capabilities

- `agent-guidance`: `askkey --skill` fails if the program is not in an app bundle.

## Impact

- `scripts/bundle.sh`: copies the skill file.
- `Sources/AskKeyCore`: new installation logic. `CommandLineTool.swift` shares its Applications folder check.
- `Sources/askkey`: new view in `MainView`.
- `Resources/en.lproj/Localizable.strings`, `README.md`, tests.
- No new dependencies. No change to secret handling or to the output of `askkey --skill`.
