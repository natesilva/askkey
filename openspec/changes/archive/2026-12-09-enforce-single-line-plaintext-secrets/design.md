# Design

## Context

Values are opaque `Data` in the keychain, and validation currently happens at the point of use: `exec --env` refuses only NUL, the window refuses non-text values at show and copy, and a multi-line value from standard input is stored as received. The earlier multiline work (reverted) established that the store is a valid chokepoint for value rules.

## Goals / Non-Goals

**Goals:**

- One value rule (single-line, plain text), enforced once, before items change or dialogs appear.
- The same rejection wording in both surfaces, differing only in presentation.

**Non-Goals:**

- No multi-line support in any surface.
- No change to `get`, `list`, `remove`, `exec`, dialogs, or the agent skill.
- No content-type metadata; the store stays schema-free.

## Decisions

**1. The store validates, the input layers shape values.** `SecretStore.add` and `SecretStore.replace` reject non-conforming values with `AskKeyError(.invalidInput)` before `addIndex`, before the approval, and before any window state change. The window owns no second copy of the rule: a store rejection flows to the model's failure message unchanged. The window check in `SecretsModel.validatedValue` keeps only the empty-value rule. Alternative: validate also in the window; two sites drift for future callers.

**2. Single-line means no character that Unicode counts as a line break.** The check decodes the bytes and rejects every `isNewline` character: LF, VT, FF, CR, NEL, and the line and paragraph separators U+2028 and U+2029. Plain text means valid UTF-8 without NUL. The wider set is required in practice: the sheets replace each pasted line break with one stored character (docs/platform-findings.md records 18 characters from three 5-character lines), so a pasted private key would otherwise store line separators. Alternative: reject only U+000A and U+000D; a pasted multi-line value would then slip through with separators in it.

**3. One trailing newline is still removed from standard input before the rule applies.** `echo token | askkey add token` keeps working; `printf 'a\nb\n'` strips to `a\nb` and is then rejected. The window keeps no equivalent rule because the field already collapses pastes.

**4. The release path keeps its NUL guard as defense in depth.** Values produced under the contract cannot trigger it.

## Risks / Trade-offs

- [Piping a multi-line secret used to store; it now fails] → Intent of this change; the message names the rule. `get` stays the exact-bytes channel for any consumer.
- [Carriage returns from Windows files are rejected rather than normalized] → Faithful-bytes principle: normalization belongs to the producer.

## Migration Plan

The app was never published and no data compatibility is kept.

## Open Questions

- None.
