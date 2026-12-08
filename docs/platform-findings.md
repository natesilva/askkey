# Platform findings

## Not tested

- SSH when no one is logged in at the Mac. Task 6.3 tests it in the macOS 15 VM.
- `tmux` started locally and attached over SSH. A plain SSH session already shows the dialog, so no different result is expected.
- Synthetic input into the password dialog from a process with Accessibility permission. Assume that it is possible.
- All behavior on macOS 15. Task 6.3 tests it.

## 1.1 Provisioning profiles (checked 2026-12-07 with `security cms -D`)

| Profile | Type | Devices | Expires |
|---|---|---|---|
| `askkey release` | Developer ID | all | 2044-12-03 |
| `askkey spike` | Developer ID | all | 2044-12-03 |
| `askkey dev` | macOS development | the development Mac only | 2027-12-08 UTC |

- The Team ID is `K3E5T8BDA7`. Each profile contains the matching application identifier and a signing identity that is installed on the development Mac.
- All three profiles authorize `keychain-access-groups` = `K3E5T8BDA7.*`. Any of them can therefore claim any access group of the team. Only the entitlements chosen at signing time separate release, development, and prototype secrets.
- The development signing certificate expires 2027-08-20, before the development profile.

## Prototype results without dialogs (2026-12-07, macOS 27.2.1)

The prototype used the `.spike` identifier. Its source was removed after these tests.

- A Developer ID signed app bundle with the `.spike` profile can add items with each of the three access control flag sets.
- It also runs through a symlink, but `Bundle.main` then does not find the bundle. Identifiers and the access group must not be read from `Bundle.main`.
- **An item with biometry or passcode access control cannot be queried without UI.** Queries for attributes, a persistent reference, or existence return `errSecInteractionNotAllowed` (-25308). With `kSecUseAuthenticationUISkip` the item is reported as not found.
- An item without such access control can be queried without UI.
- Without UI, `SecItemAdd` of an existing name returns `errSecDuplicateItem`, `SecItemDelete` succeeds, and `SecItemUpdate` fails with -25308.
- A program signed with the development access group finds none of the prototype items, and gets -34018 if it names the prototype group.
- `security find-generic-password` does not find the items.
- `DYLD_INSERT_LIBRARIES` did not load a library into the prototype. The same library loaded into an unhardened control program.

## Prototype results with dialogs (2026-12-07, macOS 27.2.1, run through a symlink)

- `evaluateAccessControl` on a newly built access control, with the same flags as a stored item, authorizes the read of that item. The item's own access control does not need to be read first.
- The prototype names the flag set with `.companion` "default" and the set without it "nowatch". In the design they are now the `--watch` policy and the default policy.
- Flags with `.companion`: the dialog offers Touch ID, password, and Apple Watch.
- Flags without `.companion`: Touch ID and password. Nothing appears on the Watch.
- Biometry-only flags: Touch ID only.
- One approval of the strictest policy reads all named items, with no second dialog.
- macOS enforces each item's policy: after a Watch approval of the default access control, reads of the no-watch and biometry-only items fail with -25308.
- The Mac dialog title is "<bundle name> is trying to <reason>." The system adds the period and can wrap a name at a hyphen.
- **The Watch shows only the Mac name and the app icon.** It does not show the reason, so a Watch approver cannot see which secret or operation they approve.
- Not yet tested: approval by typed password.
- Update, read, and delete succeed with an evaluated context, for the default and biometry-only policies, with no second dialog. A typed password works as approval.
- Invalidating the context removes an unanswered dialog. The evaluation fails with `LAError` -9 (app cancel).
- **The system cuts the reason text at 512 characters, with no mark.** The dialog grows in height to show the text up to that point.
- After a fingerprint is added, a biometry-only item that was stored before is reported as not found (-25300) for read and delete. A new item can be added under the same name. Removing a fingerprint has the same effect on items stored before the removal.
- Keychain Access shows the index item under "iCloud" and does not show the protected items.
- Over SSH to the same user with a console session, keychain add, delete, and index queries work. **A request for approval shows the dialog on the Mac screen** and waits until the limit. It does not fail at once, and the dialog does not show that the caller is remote.
- The app icon appears on the Mac dialog and on Apple Watch when the bundle is in `~/Applications` and registered with `lsregister -f`, also when it is started through a link. With the bundle in a temporary folder, both showed a placeholder.
- The program name in the dialog does not follow the name of the link that starts the program.
