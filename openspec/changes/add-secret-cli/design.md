# Design

## Context

See `proposal.md` for the motivation, `docs/kctouch-review-notes.md` for the failures to avoid, and `docs/plan-review.md` for an adversarial review. The repository has no source code.

The threat is a malicious process that runs as the user. The guarantee is: no stored value is released without a user approval, and the dialog on the Mac names the secrets. The guarantee does not say who asked, what the receiving program will do, or that a released value stays private.

The data-protection keychain requires the `keychain-access-groups` entitlement. That entitlement must be authorized by a provisioning profile, and a bare executable cannot contain a profile. Prototypes prove this path. `docs/platform-findings.md` records the platform behavior that this design depends on.

## Goals / Non-Goals

**Goals:**

- macOS enforces the read check. No code path in askkey can release a stored value without it.
- Little code, because an older signed build keeps access to the secrets.

**Non-Goals:**

- Protecting a value after release. Other processes of the same user can read the environment of an `exec` child.
- Verifying what an `exec` program will do. The caller controls its environment, working directory, configuration, and files in user-writable locations. The path and arguments in the dialog are hints.
- Identifying the caller. A process name is chosen by the process.
- Defending against replacement of the installed app or its `PATH` link. A replacement cannot read stored secrets, but it can capture a value typed into `add`.
- Defending against a process that can sign with the user's signing identity.
- Installing the `ak` alias. Users can define `alias ak=askkey`.

The README states these limits. The dialog does not, because its space is limited.

## Decisions

### Data-protection keychain with `SecAccessControl`
Each secret is a generic password item: service is the bundle identifier, account is the name, with `WhenUnlockedThisDeviceOnly`. Every query names the data-protection keychain and one access group. The store cannot construct an add without an access control.

Alternatives: a check inside the tool on login keychain items can be skipped. Secure Enclave files (`age-plugin-se`) let any process ask for decryption with its own dialog text.

### An index item for each secret
macOS cannot query a protected item without a dialog, not even to see that it exists. Each secret therefore has a second item without access control: service `<identifier>.index`, account the name, data the policy. `list`, the checks before a dialog, and the choice of access control use only the index.

`add` writes the index first and then the protected item. `rm` deletes the protected item first and then the index. A protected item therefore always has an index entry, and an interrupted operation leaves a visible name that `rm` removes.

Only askkey's access group and Apple's own tools can change the index. A wrong policy there makes a read fail, because macOS enforces the policy of the protected item.

Two states need handling:

- Index present, protected item not found (interrupted `add`, or changed fingerprints): a read fails with status 65, and `rm` treats the missing item as already deleted.
- Protected item present, index missing (deleted in Keychain Access): `add` finds a duplicate protected item, keeps the new index entry, fails with status 73, and says to run `rm` and add again.

### The standard access control flag for each policy

| Policy | Flags |
|---|---|
| default | `.userPresence` |
| `--biometry-only` | `.biometryCurrentSet` |

The default follows the behavior that Apple designs for user presence, including Apple Watch approval and future methods. It works on a Mac with no enrolled fingerprint.

Rejected: an explicit combination that excludes Apple Watch, with `--watch` to add it. `.biometryAny .or .devicePasscode` cannot be stored without an enrolled fingerprint, so it needed a special case for each hardware state. The cost of the standard flag is that the watch does not show the secret or operation.

### Approval is bound to the item's access control
askkey creates one `LAContext` with no reuse duration, builds an access control with the flags of the strictest policy among the named secrets, and calls `evaluateAccessControl` on it. It then reads every item with that context while further interaction is disallowed, so a second dialog cannot occur. The context is invalidated after the reads, or after 60 seconds without an answer.

A general `LAPolicy` is not used, because it is not tied to the item and can offer other methods.

### Approval for replace and delete is enforced by askkey
macOS is not expected to require presence for these operations. Only code in the access group can reach the items, so a check inside askkey is sufficient. Replace deletes and then adds after approval; if the add fails, the old value is lost. Deletion of a biometry-only secret evaluates the biometry policy, so that an unreadable secret can be removed.

### `exec` replaces the askkey process
askkey resolves the program to an absolute path before the dialog, sets the variables, removes every `DYLD_*` variable, and calls `execve` on that path. Signals and exit status then need no forwarding.

### Dialog text
The system shows "askkey is trying to <reason>.", so the reason is a verb phrase without a final period. Names are restricted to ASCII. Path and arguments are escaped to printable ASCII. The order is fixed and only arguments are shortened. The parent process is not shown.

### Swift package inside a hand-assembled app bundle
A library target holds storage, approval, and message construction. An executable target holds the commands, using `swift-argument-parser`. A `mise` task assembles `askkey.app`, embeds the profile, and signs with the hardened runtime. Installation copies the app to `~/Applications` and links the inner executable into `PATH`.

The bundle has its own icon. `Bundle.main` does not find the bundle through the symlink, so askkey reads its identifier and access group from the entitlements in its own signature.

The library boundary lets a later UI reuse the logic. An Xcode project is the alternative if the manual assembly fails.

### Three signing identities
| Use | Identifier |
|---|---|
| release | `com.natesilva.askkey` |
| development | `com.natesilva.askkey.dev` |
| platform prototypes | `com.natesilva.askkey.spike` |

Each has its own access group and profile. Nothing is signed with the release group before the approval code is complete. No build has `get-task-allow`. A profile can possibly authorize `TEAMID.*`, so the build task, not the profile, keeps the groups apart. Team ID, identifier, and profile path are build settings, so that other people can build from source.

### Skill text compiled into the binary
A string literal avoids resource lookup through the symlink.

## Risks / Trade-offs

- [The index and the protected item disagree] -> Fixed write order. Reads fail closed.
- [A published build with a flaw cannot be revoked] -> The only remedy is a new access group and a migration of items. Review security code again before the first release.
- [A process with Accessibility permission that knows the password types it into the dialog] -> Not tested. Assume that it is possible, and document it. `--biometry-only` has no password.
- [The system cuts long dialog text] -> Measure the limit before writing the text construction.
- [The user approves without reading] -> One dialog for each invocation keeps the number of dialogs low. Watch approval increases this risk, because the watch shows no details. The README states this, and `--biometry-only` excludes the watch.
- [A biometry-only secret becomes unreadable] -> The `add` help text states this.
- [Keychain Access can possibly show or delete items] -> Record the behavior in the first task group.

## Open Questions

None that change the specs or tasks. Public distribution is a later change.
