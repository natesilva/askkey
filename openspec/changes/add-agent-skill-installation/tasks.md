# Tasks

## 1. Skill file

- [x] 1.1 Move the text of `Skill.document` to `Resources/skills/askkey/SKILL.md` without content changes
- [x] 1.2 Make `--skill` print the file from `Bundle.app`, fail with an `askkey:` message if it is missing, and delete `Skill.swift`
- [x] 1.3 Change `SkillTests` to read the repository file, and keep the check that `--skill` does not open the store
- [x] 1.4 Copy `Resources/skills` into the bundle in `scripts/bundle.sh`
- [x] 1.5 Build the dev app, compare the file with the `--skill` output through the command link, and run `codesign --verify --strict`

## 2. Core

- [x] 2.1 Move the Applications folder check out of `CommandLineTool` into a shared function
- [x] 2.2 Add `AgentSkill` with the destination list, states, obstacle, and installation
- [x] 2.3 Add tests: new folders, installed through a link chain, stale, foreign file and folder, two skill folders that are the same folder, one failed destination, app outside Applications

## 3. Window

- [x] 3.1 Add the "Agent skill" view with checkboxes, state, install button, failure text, and the move message, and add it to `MainView`
- [x] 3.2 Add the new strings to `Resources/en.lproj/Localizable.strings`

## 4. Documentation and verification

- [x] 4.1 Replace the manual commands in the README "AI agents" section
- [x] 4.2 Run `swift test`
- [x] 4.3 Check the window with a release app in Applications and outside it
- [ ] 4.4 Confirm that Claude Code, Codex, OpenCode, Pi, and Hermes Agent each load the linked skill
