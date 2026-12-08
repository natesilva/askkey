# Proposal

## Why

A security review (`docs/security-review.md`) found no way to release a value without approval, but it found ways to mislead the user and statements in the documents that are not true.

## What Changes

- When a name already exists, `add` states its policy and says to delete it if the user did not add it. Today a process can create a name first with a weaker policy, and the message leads the user to keep that policy.
- The dialog shows repeated spaces as escapes, and `exec` resolves a program path that contains `.` or `..` before it shows it.
- An index entry with an unrecognized policy no longer stops every command.
- `askkey --version` identifies a build.
- The agent skill says how `get` may be used.
- Documents are corrected: stale platform findings, checklist claims, the behavior of deletion after a fingerprint change, and limits that the README does not state.

Not changed: a limit on the number or length of names in one dialog, and the minor findings L4 to L6.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `secret-storage`: message for an existing name, deletion of an unreadable secret, unrecognized index entries.
- `secret-access`: dialog text for spaces and program paths, build version.
- `agent-guidance`: use of `get`.

## Impact

`Sources/AskKeyCore`, `Sources/askkey`, tests, `scripts/bundle.sh`, `README.md`, and `docs/`. No change to stored items or access control.
