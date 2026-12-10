# Design

## Context

See proposal.md for motivation. Current state that shapes the design:

- The executable is a Swift ArgumentParser root command (`AskKeyCommand`) with five subcommands: `Add`, `Get` (struct/file naming gives `get`), `Exec`, `List`, `Remove`. `Remove` already carries the `rm` alias and `List` already carries `ls`.
- `SecretStore` (in AskKeyCore) exposes `add`, `release`, `replace`, `remove`, `list`, plus existence checks. `add` requires absence and shows no askkey dialog; `replace` requires existence and shows the standard approval through `Access.replace`. The window flows (`SecretsModel`) call `add` and `replace` directly and keep doing so.
- The skill document is a single source file: `Resources/skills/askkey/SKILL.md`. `--skill` prints it and installs link to it.
- The app has never been distributed; there is no compatibility constraint on the CLI surface, core type names, or installed skill copies.

## Goals / Non-Goals

**Goals:**

- One command name per CLI operation, matching the majority vocabulary: `get`, `list`, `set` (upsert), `remove` (+ `rm`, `delete`), `run`.
- An approval dialog that says exactly what happens, including "this set replaces the value" when the name exists.
- Internal names that match the verbs (`Access.run`, `RunRequest`), so "exec" and "add" do not survive as stale jargon.

**Non-Goals:**

- Any change to the window flows (Store, Replace Value, Show, Copy) or their specs.
- Any change to the storage model, protection, exit status numbers, or the `--env` allowlist design of env delivery.
- Renaming the `secret-access`, `secret-storage`, or `agent-guidance` capabilities.
- Keeping `add` as an alias of `set`: classic `add` means create-only, and an alias with silently different semantics invites misuse.

## Decisions

1. **`set` composes the existing store paths; no new storage logic.** `SecretStore.set(name, value:)` wraps `add` and `replace`: it calls `add`, and if the index reports the name exists, it calls `replace`. This keeps the store's protected paths intact, inherits both validations (single-line text before any dialog), and handles the create-versus-replace race: a name that appears between the check and the write falls back to `replace` instead of failing with status 73. Alternative considered: branch in the `Set` command on `requireAbsent`/`requireExisting`. Rejected: the store owns approvals, so the composition belongs next to `add` and `replace`.

2. **Dialog wording comes from `Access.replace`, unchanged.** When `set` replaces, the approval is `Access.replace(name)`, whose reason already says the value is replaced; the new "Set dialog when the value is replaced" scenario is satisfied by the existing reason text. When `set` creates, no askkey dialog appears, as today.

3. **The command struct is `SetCommand`, not `Set`.** A module-level type named `Set` shadows the Swift standard library collection type inside the executable module and invites confusing collisions later. `SetCommand` carries an explicit `commandName: "set"`. `Run`, `Get`, `List`, and `Remove` keep their plain names.

4. **Rename the core types that carry the old verbs.** `Access.exec` becomes `Access.run`, `ExecRequest` becomes `RunRequest` (files and tests follow). Alternative considered: keep `ExecRequest` as an internal detail. Rejected: after the rename the only "exec" left in the repo would be dead vocabulary that the next reader has to decode.

5. **Command list and version bump.** `AskKeyCommand` lists `SetCommand`, `Get`, `Run`, `List`, `Remove` in that order; `CommandConfiguration.version` moves to 0.3.0, because the CLI surface changes. The abstract, discussion, and the `--skill` flag stay as they are ("--skill" stays a flag per the decision in the proposal).

6. **One file to edit for agent guidance.** The skill text lives only in `Resources/skills/askkey/SKILL.md`; there is no generated duplicate to keep in sync.

## Risks / Trade-offs

- [Main-spec requirement order changes at archive.] The REMOVED-plus-ADDED pairs ("Run gives secrets...", "Storing...", "Storing fails without protection") move those requirements to the end of their spec files; the delta format needs renames to be removals plus additions because scenario names are matched against the current spec. → Cosmetic only; reorder the main spec files by hand after archive if the ordering bothers you.
- [Stale scenario names.] "Exec dialog", "Add help", "Limits of exec", and "Interrupted add" keep their names because the delta format treats scenario names as identifiers. → Their bodies describe the new verbs; rename them in a later spec-only change if wanted.
- [`set` silently replaces when the name exists.] A caller who believed `set` never overwrites can lose a value. → The dialog names the secret and says the value is replaced, which is the approval the spec requires.

## Migration Plan

None. The app was never distributed; a revert reverts.
