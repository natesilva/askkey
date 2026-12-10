# agent-guidance Specification

## Purpose

Gives AI agents the instructions that they need to use askkey safely, from the installed tool itself.

## Requirements

### Requirement: The tool prints an agent skill
`askkey --skill` SHALL write a complete `SKILL.md` document, with `name` and `description` frontmatter, to standard output. It MUST NOT access any secret or show a dialog. A program that is not in an app bundle has no document, and SHALL fail with an `askkey:` message.

#### Scenario: Print the skill
- **WHEN** an agent runs `askkey --skill`
- **THEN** it receives the document and the exit status is 0

#### Scenario: Program outside an app bundle
- **WHEN** a program that is not in an app bundle runs with `--skill`
- **THEN** it prints an `askkey:` message and the exit status is 1

### Requirement: Help text points to the skill
`askkey --help` SHALL tell AI agents to run `askkey --skill` before other use.

#### Scenario: Help
- **WHEN** an agent runs `askkey --help`
- **THEN** the output names `--skill`

### Requirement: Skill content for safe use
The skill SHALL instruct an agent to prefer `exec` over `get`, keep values out of its output and files, state the exact command and secret names to the user before a dialog, stop after a refusal or time limit without a retry, and never seek another way to obtain a secret.

#### Scenario: Before a dialog
- **WHEN** an agent reads the skill
- **THEN** it finds that it must tell the user the command and secret names first

### Requirement: Skill content about limits
The skill SHALL say that `exec` keeps a value out of the agent transcript and gives no other protection, and that the user must refuse a dialog that they did not expect.

#### Scenario: Limits of exec
- **WHEN** an agent reads the skill
- **THEN** it does not find a claim that `exec` protects the value from other programs

### Requirement: Skill content about exit statuses
The skill SHALL explain askkey's exit statuses, and that after `exec` a status without an `askkey:` message comes from the program.

#### Scenario: Refusal guidance
- **WHEN** an agent reads the skill
- **THEN** it finds that status 77 with an `askkey:` message means stop and ask the user

### Requirement: Skill content about values
The skill SHALL say that values are single-line text, and that `askkey add` rejects values with line breaks, NUL characters, and bytes that are not text.

#### Scenario: Value rules in the skill
- **WHEN** an agent reads the skill
- **THEN** it finds that a credential with line breaks, such as a private key, does not fit askkey

### Requirement: Skill content about get
The skill SHALL allow `get` only when its output goes directly to a program that reads the secret from standard input, and never to the agent, a file, or a command that the agent reads back.

#### Scenario: Program that reads standard input
- **WHEN** an agent reads the skill
- **THEN** it finds the one permitted use of `get`
