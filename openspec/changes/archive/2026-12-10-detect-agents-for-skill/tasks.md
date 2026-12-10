# Tasks

## 1. Detection

- [x] 1.1 Add the directory list of each destination and `Installation.isDetected` to `AgentSkill`. Verify with tests in `AgentSkillTests` for each scenario of "Detect agents by their directories", then run `mise run test`.

## 2. Window

- [x] 2.1 In `AgentSkillView`, show the skill folder in each row, and show "Not detected" in place of the switch for a destination that is not detected. Verify with `swift build`.
- [x] 2.2 Update the agent skill section of `README.md` for detection. Verify that the text agrees with the delta spec.

## 3. Integration

- [x] 3.1 Run `mise run install:release` and examine the Setup page with one detected and one absent agent directory. The development build does not show the skill rows.
