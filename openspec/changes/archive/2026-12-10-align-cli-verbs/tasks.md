# Tasks

## 1. Core renames (AskKeyCore)

- [x] 1.1 Rename `Access.exec` to `Access.run` and its dialog localization keys from `dialog.exec.*` to `dialog.run.*` in `Sources/AskKeyCore/Access.swift` and `Resources/en.lproj/Localizable.strings`; the dialog text stays "run a program with this secret". Verify: `swift build` succeeds and the localization test suite passes.
- [x] 1.2 Rename `ExecRequest` to `RunRequest` with its file (`Sources/AskKeyCore/ExecRequest.swift`) and test file (`Tests/AskKeyCoreTests/ExecRequestTests.swift`); update all call sites. Verify: `swift test AskKeyCoreTests.RunRequestTests` (or suite) passes.
- [x] 1.3 Add `SecretStore.set(name, value:)` that calls `add` and falls back to `replace` when the index reports the name exists, plus store tests for: set on a new name stores without a dialog, set on an existing name replaces after approval, and a non-text value fails with status 64 before any approval. Verify: new `SecretStoreTests` case `set` paths pass.

## 2. CLI verbs (Sources/askkey)

- [x] 2.1 Rename `Sources/askkey/Exec.swift` to `Run.swift` with `struct Run` (command `run`), using `RunRequest`; keep the repeatable `--env VAR=NAME` option and the post-`--` command. Verify: the command-line tool tests still drive env delivery through the new verb.
- [x] 2.2 Rename `Sources/askkey/Add.swift` to `SetCommand.swift` with `struct SetCommand` and `commandName: "set"`, drop `--replace`, and call `store.set`; keep the hidden prompt, the twice-typed check, and the single-line value rules. Verify: tests cover set on a new name (no dialog), set on an existing name (approval), and refusal leaves the old value.
- [x] 2.3 Add `delete` to `Remove` aliases (`["rm", "delete"]`), set the subcommand order in `AskKeyCommand` to set, get, run, list, remove, and bump `version` to 0.3.0. Verify: `askkey --help` lists the new verbs (with `rm` and `delete` under `remove`) and `askkey --version` prints 0.3.0.
- [x] 2.4 Update the command-line tool tests that name `add` or `exec` to the new verbs and remove tests of the gone fail-if-exists path (status 73 stays only for races and the window). Verify: the full command-line tool test group passes.

## 3. Guidance and docs

- [x] 3.1 Update `Resources/skills/askkey/SKILL.md`: "Prefer `run` to `get`", the example `askkey run --env GH_TOKEN=github-token -- gh pr create`, and `askkey set NAME` in the rules; update the expectations in `Tests/AskKeyCoreTests/SkillTests.swift` in the same task. Verify: `swift test AskKeyCoreTests.SkillTests` passes and `askkey --skill` prints the updated document.
- [x] 3.2 Update README.md command examples (`add` to `set` without `--replace`, `exec` to `run`) and any other user-facing strings that name the old verbs. Verify: `rg '"askkey (add|exec)'` over Sources, Resources, and README.md returns nothing outside history and specs.

## 4. Integration checks

- [x] 4.1 Run the whole suite with the project's pinned tooling (`mise exec -- swift test`) and smoke-test the binary: `askkey set token` twice (create without dialog, then replace with dialog), `askkey run --env T=token -- /usr/bin/true`, and `askkey rm token` succeeds while `askkey delete` still works after re-creating. Verify: all suites pass and the smoke path behaves as the specs describe.

## 5. Review fixes

From the ponytail-review pass by a claude worker on the completed change.

- [x] 5.1 Rewrite the README "Adding needs no approval" bullet so it says what to do when `set` shows a replace dialog for a name you did not store: cancel, `askkey remove NAME`, run `set` again. Verify: the bullet reads as instructions for a pre-planted name.
- [x] 5.2 Cover a refused `set` replacement in the store tests. Verify: `SecretStoreTests.refusedSetReplacementKeepsTheOldValue` passes and the old value stays.
- [x] 5.3 Remove status 73 from the CLI surface: shorten the `nameExists` message, drop the message assertion in the add test, delete the 73 rows from the README and SKILL.md status tables, and change the delta spec so "Failures release nothing" no longer names 73. The enum case stays for the window. Verify: the suite passes, `rg '73'` finds no 73 row in README.md or SKILL.md, and the window tests still pass.
- [x] 5.4 Correct the artifact file name to `SetCommand.swift` in proposal.md and tasks.md. Verify: `rg 'Set\.swift' openspec/changes/align-cli-verbs` returns nothing.

## Workflow follow-up

- Archive the change after review; the archive will move requirements removed-and-added by this delta to the end of their main spec files, so reorder them there by hand if wanted.
- When the change is completed, remind the user about the deferred idea: how the approval dialog should word a `set` that creates versus one that overwrites (the follow-up that this proposal intentionally left out).
