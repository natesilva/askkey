# Proposal

## Why

The Setup page offers the skill for each agent, also for agents that the user does not have. If the user turns on such a switch, askkey creates directories for an agent that is not there. The page also does not show where askkey puts the skill.

## What Changes

- The Setup page continues to list each destination.
- A destination has a switch only if askkey detects one of its agents. Otherwise the row shows "Not detected".
- askkey detects an agent by its directory in the home folder, not by a program search.
- Each row shows the skill folder of the destination.
- askkey no longer creates the directory of an agent. It still creates the `skills` folder in that directory.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `skill-installation`: the window offers installation only for detected agents and shows the skill folder of each destination.

## Impact

- `Sources/AskKeyCore/AgentSkill.swift`
- `Sources/askkey/AgentSkillView.swift`
- `Tests/AskKeyCoreTests/AgentSkillTests.swift`
- `README.md`
