# Platform findings

## Not tested

- `tmux` started locally and attached over SSH. A plain SSH session already shows the dialog, so no different result is expected.
- Synthetic input into the password dialog from a process with Accessibility permission. Assume that it is possible.
- Why Keychain Access shows the index items under "iCloud". askkey stores them with `ThisDeviceOnly` and does not mark them to sync.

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
- The prototype compared explicit flag sets with and without `.companion`. askkey no longer uses them; see the decision below.
- Flags with `.companion`: the dialog offers Touch ID, password, and Apple Watch.
- Flags without `.companion`: Touch ID and password. Nothing appears on the Watch.
- Biometry-only flags: Touch ID only.
- One approval of the strictest policy reads all named items, with no second dialog.
- macOS enforces each item's policy: after a Watch approval of the default access control, reads of the no-watch and biometry-only items fail with -25308.
- The Mac dialog title is "<bundle name> is trying to <reason>." The system adds the period and can wrap a name at a hyphen.
- **The Watch shows only the Mac name and the app icon.** It does not show the reason, so a Watch approver cannot see which secret or operation they approve.
- Update, read, and delete succeed with an evaluated context, for the default and biometry-only policies, with no second dialog. A typed password works as approval.
- Invalidating the context removes an unanswered dialog. The evaluation fails with `LAError` -9 (app cancel).
- **The system cuts the reason text at 512 characters, with no mark.** The dialog grows in height to show the text up to that point.
- After a fingerprint is added, a biometry-only item that was stored before is reported as not found (-25300) for read and delete. A new item can be added under the same name. Removing a fingerprint has the same effect on items stored before the removal.
- Keychain Access shows the index item under "iCloud" and does not show the protected items.
- Over SSH to the same user with a console session, keychain add, delete, and index queries work. **A request for approval shows the dialog on the Mac screen** and waits until the limit. It does not fail at once, and the dialog does not show that the caller is remote.
- The app icon appears on the Mac dialog and on Apple Watch when the bundle is in `~/Applications` and registered with `lsregister -f`, also when it is started through a link. With the bundle in a temporary folder, both showed a placeholder.
- The program name in the dialog does not follow the name of the link that starts the program.

## macOS 15.6.1 VM, no enrolled fingerprint (2026-12-07)

- **`SecItemAdd` fails with -25293 for any access control that contains `.biometryAny`**, also when `.or .devicePasscode` is present. The default policy of that time therefore could not store a secret on such a Mac.
- `.userPresence`, `.devicePasscode`, and `.devicePasscode .or .companion` can be stored there.
- `.userPresence` cannot be combined with `.or .companion` (`paramErr`).
- `askkey add --biometry-only` fails with status 69 and stores nothing, as specified. The failed default adds also left nothing behind.
- **A dialog for `.userPresence` offers Apple Watch approval** (2026-12-08, macOS 27.2.1; approved on the Watch, between two control requests that included `.companion`). An earlier test with no request on the Watch was invalid, because the Watch was not responding. It could therefore not be the default while Apple Watch was to be opt-in.
- **Decision (2026-12-08):** the default policy uses `.userPresence`, and `--watch` was removed.

## Option 1 verification (2026-12-08)

Release build, macOS 27.2.1:

- Default policy: approved with Touch ID, with the typed password, and on Apple Watch. Each invocation showed a new dialog.
- `--biometry-only`: no password option and no Watch request. A default request approved on the Watch followed as the control.
- No answer for 60 seconds: status 75.
- The Watch does not receive every request that allows it. Do not conclude that a policy excludes the Watch without a control request.

macOS 15.6.1 VM, no enrolled fingerprint:

- `add` of a default secret succeeds. `add --biometry-only` fails with status 69.
- While the screen is locked, `add` failed with `User interaction is not allowed. (-25308)` (then status 1, now 69). Nothing is stored.
- A default secret was released after a typed password (status 0, value matched).
- After a fingerprint was added, `get` of a `--biometry-only` secret failed with status 65 and `rm` succeeded (release build).
- Lid closed on an external display: `get` of a `--biometry-only` secret failed at once with status 69 (`Authentication canceled`) and showed no dialog; `add` succeeded.
- SSH with no one logged in: every keychain call, also for the index, fails with `-25308`. `list`, `get`, `add`, and `rm` release and store nothing. askkey first exited with status 1; it now exits with status 69, as for a locked screen.

## App window and installation (2026-12-08, macOS 27.2.1)

- An app opened through Launch Services has no arguments and `launchd` as parent. A run from a shell does not.
- `open` from a terminal passes the terminal's environment to the app. With an empty environment, as from Finder, the app gets `PATH=/usr/bin:/bin:/usr/sbin:/sbin`.
- The account's `zsh`, started with `-l -i -c`, then returns the full `PATH` in less than 1 second. `fish` is not installed and not tested.
- `do shell script ... with administrator privileges` through `NSAppleScript` works from a hardened Developer ID app. Cancel returns error -128.
- With `LSUIElement` set, the window opened behind other windows, also when the app was switched to a normal activation policy at run time (macOS 15.6.1). Without the setting it opens in front.
- The administrator prompt on macOS 15.6.1 names `askkey` and has the buttons Cancel and OK.

- Line breaks in the reason text of an approval dialog are shown (2026-12-08).
