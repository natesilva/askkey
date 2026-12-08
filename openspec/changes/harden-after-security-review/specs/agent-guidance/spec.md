# Spec Delta

## ADDED Requirements

### Requirement: Skill content about get
The skill SHALL allow `get` only when its output goes directly to a program that reads the secret from standard input, and never to the agent, a file, or a command that the agent reads back.

#### Scenario: Program that reads standard input
- **WHEN** an agent reads the skill
- **THEN** it finds the one permitted use of `get`
