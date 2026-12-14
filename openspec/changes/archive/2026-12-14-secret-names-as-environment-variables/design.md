# Design

## Context

See `proposal.md` - Why.

The current code separates two identifiers. `SecretName` accepts `[A-Za-z0-9._/-]` and rejects a leading `-`. `RunRequest` holds a `Variable` pair, splits `--env VAR=NAME` on the first `=`, rejects a duplicate `VAR`, and writes `environment[assignment.variable]`.

The `secret-storage` spec lets a process create a secret with no approval. A hostile process can therefore create a secret whose name is a loader variable.

The store reads names through `SecretName`: `DataProtectionKeychain.index()` returns `nil` for an account that `SecretName` rejects. A name that the new rule rejects therefore disappears from `list`.

## Goals / Non-Goals

**Goals:**

- One identifier serves as the secret name and the variable name.
- The name rule lives in one place and applies to `set`, the window, `import`, and `run`.
- The approval, the pre-dialog validation, and the `DYLD_` guarantee do not change.

**Non-Goals:**

- Changing `get`, `set`, `list`, `remove`, export, or import behavior, apart from the name rule.
- Supporting old names in the new build. The store has one user, and a compatibility path would add a second name class to storage.

## Decisions

**1. Enforce the rule in `SecretName`, not in `RunRequest`.**

`SecretName` accepts 1 to 128 characters that match `[A-Za-z_][A-Za-z0-9_]*`. Every caller already builds a `SecretName`, so every surface gets the rule with no extra checks.

Alternative: keep wide names and reject only the `--env` values that are not valid variable names. Rejected because it creates two classes of name and a failure that depends on the command. `askkey set aws/prod` would succeed and `askkey run --env aws/prod` would fail later.

The 128-character limit stays for the dialog layout.

**2. Keep the `--env` option and give it one name.**

`askkey run --env GITHUB_TOKEN -- gh pr create`. `--env` still marks the values that become variables, and the post-`--` rule still separates the command.

Alternative: positional names before `--`. Rejected because a name would look like a command argument in help text and in error messages.

**3. Keep the `DYLD_` refusal in `RunRequest`, applied to the name.**

`DYLD_INSERT_LIBRARIES` is a valid environment variable name, so `SecretName` accepts it. The refusal belongs where the child environment is built. `askkey get DYLD_X` is harmless and stays available.

Alternative: refuse the prefix in `SecretName`. Rejected because it adds a storage rule that has no storage reason and blocks a harmless read.

**4. A repeated name is one secret.**

`--env GITHUB_TOKEN --env GITHUB_TOKEN` produces one dialog line and one variable. `RunRequest.access` already dedupes names for the dialog, and the environment write is the same key and value.

Alternative: keep the duplicate error. Rejected because it adds an error with no security value now that there is no second name to confuse.

**5. Remove `Variable`.**

`RunRequest.variables` becomes `[SecretName]`. `parse()` becomes a `SecretName` construction with the `DYLD_` check. `environment()` writes `environment[name.description]`. The `access` property passes the list directly.

**6. Migrate old names by hand with the current build, before the upgrade.**

No code path reads or deletes an old name. A new name is valid under both the old and the new rule, so the current build can create it:

```sh
askkey get github-token | askkey set GITHUB_TOKEN
askkey remove github-token
```

The value moves through the pipe and does not appear in a terminal. `get` shows one dialog. `set` on a new name shows none. Run the commands before the new build is installed.

Alternative: a lenient parse for stored names. Rejected because it keeps two name rules in the store and in the window for one user.

## Risks / Trade-offs

- [Old names vanish from `list` after the upgrade] -> Migrate each old name with the current build before the new build lists secrets. The current build creates the new name and removes the old name.
- [A valid name such as `PATH` or `HOME` replaces an inherited variable] -> This behavior already exists with the mapping form. The dialog names the secret, and the user can refuse.
- [Lowercase names are valid but read as unusual] -> The examples and help use upper case. The rule does not enforce it, because a lowercase variable is legal.
- [A name with no corresponding variable use, such as a password for `--password-stdin`, must still look like a variable] -> Cosmetic. `get` is unchanged and the name remains a plain identifier.

## Migration Plan

1. With the current installed build, move each stored name that the new rule rejects to a new name, and remove the old name. The commands in Decision 6 do this.
2. Install the new build.
3. Run `askkey list` and confirm that every remaining name matches `[A-Za-z_][A-Za-z0-9_]*`, then run `askkey run --env GITHUB_TOKEN -- gh pr status` to confirm delivery.

Rollback: reinstall the previous build. A name that the new rule accepts is also valid under the old rule, so the moved secrets remain readable.
