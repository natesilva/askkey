# Proposal

## Why

A secret whose value holds line breaks or binary bytes can be stored today, and then fails at the point of use: `exec --env` refuses values with a NUL, the window refuses to show non-text values, and a multi-line value in `--env` surprises consumers. Apple Passwords keeps values single-line too. Enforcing the contract at add time moves the failure before data is stored.

## What Changes

- **BREAKING** `askkey add` and `askkey add --replace` reject values that are not valid UTF-8 or that contain a NUL or a line break (U+000A or U+000D), with status 64 and nothing stored. One trailing newline is still removed from standard input first.
- The window add and replace forms show "The value must be single-line text." for such values and store nothing.
- `get`, `exec`, and the exact-bytes behavior of standard output are unchanged.
- Apple Passwords keeps values to one line; this matches that expectation.

## Capabilities

### New Capabilities

- None.

### Modified Capabilities

- `secret-storage`: new requirement, a secret value is single-line text, enforced at add and replace.
- `secrets-window`: the add form's value validation gains the user-visible rejection message.

## Impact

- `Sources/AskKeyCore/SecretStore.swift`: validation at the store boundary.
- `Sources/askkey/SecretsModel.swift`: value validation for window entry.
- `Sources/askkey/Add.swift`: help text.
- Tests for the rejected inputs and failure ordering.
