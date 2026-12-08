## MODIFIED Requirements

### Requirement: The tool prints an agent skill
`askkey --skill` SHALL write a complete `SKILL.md` document, with `name` and `description` frontmatter, to standard output. It MUST NOT access any secret or show a dialog. A program that is not in an app bundle has no document, and SHALL fail with an `askkey:` message.

#### Scenario: Print the skill
- **WHEN** an agent runs `askkey --skill`
- **THEN** it receives the document and the exit status is 0

#### Scenario: Program outside an app bundle
- **WHEN** a program that is not in an app bundle runs with `--skill`
- **THEN** it prints an `askkey:` message and the exit status is 1
