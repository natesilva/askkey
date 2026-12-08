# Design

## Context

`Skill.document` in `Skill.swift` holds the skill text as a Swift string. `CommandLineTool` links commands into the app and classifies each path as missing, installed, stale, or foreign. `scripts/bundle.sh` assembles the bundle and signs it.

## Goals / Non-Goals

**Goals:** one source for the skill text, installed skills that follow app updates, and a new agent as a small data change.

**Non-Goals:** CLI subcommand, uninstall, agent detection, custom agent locations.

## Decisions

**Link, not copy.** A copy becomes old after an app update and needs a content comparison and an update action. A link needs neither. The cost is that links break if the app moves. The window repairs them.

**The Markdown file is the source.** The skill is `Resources/skills/askkey/SKILL.md`. `bundle.sh` copies it into the bundle before `codesign`. `--skill` reads it through `Bundle.app`, which already finds the app when the command runs through its link. A SwiftPM resource was rejected because it adds a second resource bundle next to the one that `bundle.sh` assembles. A file generated from a Swift string was rejected because Markdown does not belong in source code.

A program outside a bundle (`swift run`, the test host) has no skill file. `--skill` then fails with an `askkey:` message. Tests read the file from the repository, as `LocalizationTests` does.

**Link the folder, not the file.** Agents find skills as folders that contain `SKILL.md`.

**Three destinations, not five agents.** Codex, OpenCode, and Pi read `~/.agents/skills`. Claude Code does not. Hermes Agent reads `~/.hermes/skills` by default. It reads `~/.agents/skills` only with a configuration change, which askkey does not make, so it has its own destination. A destination is a label and a folder in a list in `AskKeyCore`.

**New type `AgentSkill` in `AskKeyCore`.** It takes the program path and the home folder, as `CommandLineTool` does, so tests use a temporary home. A destination is installed if its resolved path equals the resolved skill folder of this app. It is stale if it is a link that ends in `/askkey.app/Contents/Resources/skills/askkey`. It is foreign if anything else exists there. Installation reads the state of each destination again immediately before it writes, because two skill folders can be the same folder through a link.

**Shared Applications check.** `AgentSkill` and `CommandLineTool` use one function that decides if the program is in an allowed Applications folder.

## Risks / Trade-offs

- An agent does not follow a linked skill folder. -> Test each of the five agents before release.
- The Codex location comes from third-party guides. -> Confirm it in the Codex test.
- An agent writes to its skill (Hermes Agent can). The write changes a signed app and the file that all agents read, and macOS can block it. -> Accepted. The next app update restores the file.
- The app is deleted and the links stay. -> Accepted, as for the command links.
- OpenCode also reads `~/.claude/skills`, so it can find the skill two times. -> Both have the same name and content.
