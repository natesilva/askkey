# Spec Delta

## ADDED Requirements

### Requirement: The window dialog describes the access
For a value that the window shows or copies, the dialog SHALL name the secret on its own line and SHALL say that the value appears in the askkey window or on the clipboard.

#### Scenario: Show or copy
- **WHEN** the user asks the window to show or copy `github-token`
- **THEN** the dialog names `github-token` and says that the value appears in the askkey window or on the clipboard

#### Scenario: Layout
- **WHEN** a window approval dialog appears
- **THEN** the secret name stands on its own line, and the period that the system adds follows a fixed sentence, not the name

### Requirement: One approval for each invocation that releases a value
Every invocation that releases a value SHALL require a new approval. One approval covers all secrets that the invocation names. askkey MUST NOT cache or reuse an approval across invocations, and MUST NOT offer an option to do so.

#### Scenario: Two invocations
- **WHEN** the user runs `askkey get token` two times in sequence
- **THEN** the user sees a dialog each time

#### Scenario: Several secrets
- **WHEN** one `askkey exec` names two secrets
- **THEN** the user sees one dialog that names both

## REMOVED Requirements

### Requirement: One approval for each invocation
**Reason**: The requirement has a scenario for mixed policies, and a secret no longer has a policy. The behavior that remains is stated as "One approval for each invocation that releases a value".
**Migration**: None.
