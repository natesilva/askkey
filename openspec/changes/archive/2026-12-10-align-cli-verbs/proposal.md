# Proposal

## Why

Established secret CLIs (1Password `op`, HashiCorp `vault`, Doppler, Infisical, Bitwarden `bws`, `dotenvx`) converge on one verb vocabulary: `get`, `list`, `set` (upsert), `delete`/`rm`, and `run --` for handing secrets to a child program. askkey uses outlier forms: `exec` for env delivery, `add` plus a separate `--replace` for storing. The app has never been distributed, so the verb surface can adopt the majority forms at no compatibility cost.

## What Changes

- **BREAKING** `askkey exec` is renamed `askkey run`. The repeatable `--env VAR=NAME` option and the post-`--` command stay the same.
- **BREAKING** `askkey add` is renamed `askkey set` with upsert semantics: when the name is new it stores the secret, and when the name exists it replaces the value, in one command. The `--replace` flag is removed. When the command replaces, the approval dialog says that it replaces the value of the secret, so the dialog still says exactly what happens.
- `askkey remove` gains `delete` as an alias; the existing `rm` alias stays. `askkey list` keeps `ls`.
- `askkey get`, `askkey list`, `--skill`, `--help`, and `--version` are unchanged. `--skill` stays a flag (decided: it prints a document, so it belongs with `--help` and `--version`, not in the verb set).
- The agent-facing skill document (generated text and the copy in Resources) names the new verbs.

## Capabilities

### New Capabilities

- (none)

### Modified Capabilities

- `secret-access`: the env-delivery command requirement is renamed from exec to run, and the dialog description gains a scenario for a `set` that replaces a value.
- `secret-storage`: the storing requirement becomes `set` with upsert; the fail-if-exists path and `--replace` are removed; help-text and approval requirements name the new verbs.
- `agent-guidance`: the skill-content requirements name `run` and `set` instead of `exec` and `add`.

## Impact

- `Sources/askkey/Exec.swift` and `Add.swift` are renamed to `Run.swift` and `SetCommand.swift`; `Remove.swift` gains a `delete` alias; `AskKeyCommand` lists the new subcommands.
- `Sources/AskKeyCore`: the skill document text; a store or command-level composition of `add` and `replace` for `set` (design decision).
- Tests: command-line tool tests, skill tests, store tests, and any tests that name `exec` or `add`.
