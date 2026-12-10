# Design

## Context

`AgentSkill` in `AskKeyCore` holds the destinations and gives one `Installation` for each destination. `AgentSkillView` shows each installation as a switch. See `proposal.md` for the reason for the change.

## Goals / Non-Goals

**Goals:** detection that a test can check with a temporary home folder.

**Non-Goals:** one row for each of Codex, OpenCode, and Pi. Agent locations that the user configures, for example with an environment variable. An update of the rows while the Setup page stays open.

## Decisions

**Check directories, not programs.** Agents can be installed in many places, and an app does not get the `PATH` of the user's shell. A program search was rejected because it gives wrong results for these cases.

**Each destination has a list of directories.** `~/.agents` alone is not sufficient for the shared destination, because that directory can be absent before the first skill is installed.

**Detection is part of `Installation`.** `Installation` gets `isDetected`. The view decides between a switch and "Not detected". `AgentSkill.install` does not change.

**No special case for an existing `askkey` item.** The list of each destination includes the parent of its skill folder. Thus an installed, stale, or foreign item is always in a detected destination.

## Risks / Trade-offs

- A user installs an agent and does not start it, so its directory does not exist. -> The user starts the agent one time and opens the Setup page again.
- An agent changes the name of its directory. -> The list is data in `AgentSkill.Destination`.
