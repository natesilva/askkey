# Spec Delta

## MODIFIED Requirements

### Requirement: Skill content for safe use
The skill SHALL instruct an agent to prefer `run` over `get`, keep values out of its output and files, state the exact command and secret names to the user before a dialog, stop after a refusal or time limit without a retry, and never seek another way to obtain a secret.

#### Scenario: Before a dialog
- **WHEN** an agent reads the skill
- **THEN** it finds that it must tell the user the command and secret names first

### Requirement: Skill content about limits
The skill SHALL say that `run` keeps a value out of the agent transcript and gives no other protection, and that the user must refuse a dialog that they did not expect.

#### Scenario: Limits of exec
- **WHEN** an agent reads the skill
- **THEN** it does not find a claim that `run` protects the value from other programs

### Requirement: Skill content about exit statuses
The skill SHALL explain askkey's exit statuses, and that after `run` a status without an `askkey:` message comes from the program.

#### Scenario: Refusal guidance
- **WHEN** an agent reads the skill
- **THEN** it finds that status 77 with an `askkey:` message means stop and ask the user

### Requirement: Skill content about values
The skill SHALL say that values are single-line text, and that `askkey set` rejects values with line breaks, NUL characters, and bytes that are not text.

#### Scenario: Value rules in the skill
- **WHEN** an agent reads the skill
- **THEN** it finds that a credential with line breaks, such as a private key, does not fit askkey
