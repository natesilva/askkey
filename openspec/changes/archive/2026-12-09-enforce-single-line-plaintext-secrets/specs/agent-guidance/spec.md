# Spec Delta

## ADDED Requirements

### Requirement: Skill content about values
The skill SHALL say that values are single-line text, and that `askkey add` rejects values with line breaks, NUL characters, and bytes that are not text.

#### Scenario: Value rules in the skill
- **WHEN** an agent reads the skill
- **THEN** it finds that a credential with line breaks, such as a private key, does not fit askkey
