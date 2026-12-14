# Proposal

## Why

`askkey run --env VAR=NAME` makes the caller learn two names for one thing: the stored secret name and the variable name that the program receives. No requirement needs the binding, and the product story is simpler without it. The only user is the author, so the naming convention can change now, before other people depend on it.

## What Changes

- **BREAKING** A secret name is an environment variable name: 1 to 128 characters that match `[A-Za-z_][A-Za-z0-9_]*`. Names with `.`, `/`, or `-`, and names that start with a digit, are no longer accepted.
- **BREAKING** `askkey run` takes `--env NAME` instead of `--env VAR=NAME`. The secret name is the variable name in the environment of the program.
- `askkey run` refuses a secret name that starts with `DYLD_`, because the name becomes a variable name in the child environment. The inherited `DYLD_` variables are still removed.
- A name given more than once to `--env` names one secret and produces one line in the approval dialog. The separate duplicate-variable error is removed.
- The command-line help, the skill document, the README, and the examples use upper-case names, for example `askkey set GITHUB_TOKEN` and `askkey run --env GITHUB_TOKEN -- gh pr create`.
- Existing secrets keep their stored values, but names that the new rule rejects must be stored again under a new name.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `secret-storage`: the rule for valid secret names changes from ASCII letters, digits, `.`, `_`, `/`, and `-` to `[A-Za-z_][A-Za-z0-9_]*`.
- `secret-access`: `run` accepts `--env NAME`, refuses `DYLD_` names, drops the `VAR=NAME` form and the duplicate-variable rule, and uses an upper-case name in the example of the window dialog requirement.
- `secrets-window`: the add form rejects names that are not environment variable names.

## Impact

- `Sources/AskKeyCore/SecretName.swift`: the name rule and its error message.
- `Sources/AskKeyCore/RunRequest.swift`: remove `Variable`, parse `--env` as a name, dedupe, apply the `DYLD_` check to the name.
- `Sources/askkey/Run.swift`: the option help and the value name.
- `Resources/en.lproj/Localizable.strings`: the name rule message.
- Tests: `SecretNameTests`, `RunRequestTests`, `SecretsModelTests`, and any test fixture that uses a name with a hyphen, dot, or slash.
- Documentation: `README.md`, `Resources/skills/askkey/SKILL.md`, and `docs/security-checklist.md`.
- The export format does not change. An import of an export that holds an old name fails validation with status 64, as it does today for any invalid name.
