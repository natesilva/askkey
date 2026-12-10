# Tasks

## 1. Store contract

- [x] 1.1 Add `SecretStore.requireText` (valid UTF-8, no NUL, no line-break character), called in `add` before `addIndex` and in `replace` after `requireExisting` and before the approval; invalid values fail with `AskKeyError(.invalidInput)` and the message "the value must be single-line text".
- [x] 1.2 Tests in `SecretStoreTests`: line break, carriage return, CRLF, NUL, and non-UTF-8 rejected with nothing stored; the same set through `replace` with no dialog and the old value kept; the message names single-line text.

## 2. Command line and window

- [x] 2.1 `Add.swift` discussion text says values are single-line text and rejects line breaks, NUL, and non-UTF-8 bytes.
- [x] 2.2 `SecretsModel.validatedValue` keeps the empty check; the single-line rule is enforced by the store, and its message flows to the window unchanged.
- [x] 2.3 Tests in `SecretsModelTests`: line break, carriage return, and NUL rejected with the message, and nothing stored.

- [x] 2.4 The built-in skill says that values are single-line text, with a `skillContains` assertion; the agent-guidance delta records it.

## 3. Wrapping up

- [x] 3.1 Run the suite and build; fix what fails.
- [x] 3.2 Run `openspec validate` for the change.
