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
- `defaultSize` on a `Window` scene sets the size of the first launch only. A later launch reopens the window at the frame of the last session, also after the app was killed and after the `NSWindow Frame main` key was deleted from the app's defaults. A copy of the app with another bundle identifier opened at the `defaultSize`.
- `.toolbar(removing: .sidebarToggle)` removes the sidebar toggle of a `NavigationSplitView` only when it is applied to the sidebar content, not to the split view itself.
- A binary that SwiftPM links records the deployment target as the SDK version in `LC_BUILD_VERSION` (`minos 15.0`, `sdk 15.0`), although every object file records `sdk 27.2`. The same link command run with `SDKROOT` in the environment records `sdk 27.2`, and SwiftPM does not pass `SDKROOT` to its link step.
- With `sdk 15.0` recorded, macOS 27 draws the window with the appearance of macOS 15. The toolbar has no Liquid Glass, and the separator of a `NavigationSplitView` stops below the title bar. With `sdk 27.2`, the separator runs the full height of the window.
- `-Xlinker -platform_version -Xlinker macos -Xlinker 15.0 -Xlinker <sdk version>` sets the recorded SDK version. `-sdk_version` is obsolete and has no effect.

- Line breaks in the reason text of an approval dialog are shown (2026-12-08).

## Window on the macOS 15.6.1 VM (2026-12-08)

- The release build (arm64 and x86_64, `minos 15.0`, `sdk 27.2`, Developer ID signature, not notarized) runs on the VM, which has no Xcode. The Swift runtime comes from macOS 15.
- The window has the macOS 15 appearance: no Liquid Glass, and the separator of the split view stops below the title bar.
- Verified with the account password: add (no dialog), list, show (one dialog, then the value on screen), the hide after 30 seconds, copy while the value is shown (no dialog, the clipboard holds the value), replace (one dialog, the policy unchanged), delete (one dialog), and the setup page while no secret exists.
- A biometry-only add fails with status 69 and stores nothing. The window shows the message of the store, which names the `--biometry-only` option of the command line.
- An app that is launched while the screen is locked reads the index without a failure and lists the secrets. A locked screen does not make the first read of the list fail.
- The single-line value field of the sheets does not keep line breaks. Pasting three lines of five characters gave 18 characters.
- `navigationSplitViewColumnWidth` has no effect on a sidebar whose content is a `VStack` that holds the `List`. The sidebar is 140pt wide, and two toolbar items in the sidebar fall into the overflow menu. A frame with `minWidth: 200, idealWidth: 240, maxWidth: 320` on the `VStack` gives a 200pt sidebar, where both items fit. The modifier on the `List` inside the `VStack`, and `.navigationSplitViewStyle(.balanced)`, change nothing.
- The approval dialog for a replace opened without keyboard focus in its password field while the value field of the sheet had the focus. Releasing that focus first fixes it.
- A frame with only `minWidth` on the `VStack` sets the sidebar width of the first launch and keeps the content as wide as the column after the divider moves. The window then writes `NSSplitView Subview Frames main, SidebarNavigationSplitView` to its defaults, and a later launch restores that width (checked 2026-12-14 with `minWidth: 320`).
- A selected sidebar row draws its name in a bold font that is wider than the width the row lays out. A short name was cut off while the row had room for it. Giving the name the remaining width fixes it.


## Removal of biometry-only (2026-12-08)

- Decision: the biometry-only policy was removed. Every secret uses `.userPresence`, and the store keeps no policy.
- The entries above that describe biometry-only are kept as a record of what was tested before the removal.

## Index item dates (2026-12-09, development build)

Checked with a temporary command in the development build, which created a test secret and deleted it afterwards.

- `SecItemUpdate` on the value item, with an `LAContext` that forbids interaction, returns -25308 (`User interaction is not allowed.`). A value cannot be updated in place without a dialog.
- `SecItemUpdate` on the value item with `kSecUseAuthenticationUISkip` returns -50. That combination is not a valid check for an update.
- `SecItemUpdate` on the value item with an evaluated context returns 0, and the new value reads back with the same context. The context forbids interaction after the approval, so a second dialog would have failed with -25308.
- `SecItemUpdate` on the index item, with no context, returns 0. The index item can be updated in place without a dialog.
- The index item carries `kSecAttrCreationDate` and `kSecAttrModificationDate`. After an update two seconds later, the modification date moved and the creation date stayed.
- `SecItemDelete` on the value item and on the index item, with no context, returns 0 for both.
- The in-place replace of the store moves the modification date of the index item to the time of the replacement and leaves the creation date.

## Delayed loading of Sparkle (2026-12-18, macOS 27.2.0 and macOS 15.6.1 VM)

Checked with an ad hoc signed copy of the bundle without the hardened runtime, because the hardened runtime ignores the `DYLD_PRINT_*` variables.

- With `-delay_framework Sparkle`, the program has one load command for Sparkle, with the `delay-init` attribute, for both architectures. The normal link that SwiftPM adds does not cancel the delay.
- `askkey list` and `askkey --version`, started through a link, map the file of the Sparkle library and never initialize it (`move loaded to delayed: Sparkle`). No Sparkle code runs.
- `askkey-app` with a feed address initializes Sparkle when the window creates the updater (`move delayed to loaded: Sparkle`).
- `@executable_path` in the run path finds the framework also when the command starts through a link outside the bundle.
- SwiftPM takes the identity of a package from the name of its folder. A checkout in a folder named `sparkle` does not build, because the name is the same as that of the Sparkle package.
- `xcrun --show-sdk-version` failed on a Mac with Xcode 27.3 and older Command Line Tools. `xcrun --sdk macosx --show-sdk-version` works.

## Updates with Sparkle 2.11.0 (2026-12-18, macOS 15.6.1 VM)

Checked with Developer ID signed builds that were not notarized, a test signing key, and a feed on the local network.

- On the first launch, Sparkle stores the current time as the time of the last check and does not check. The first automatic check is therefore at least one day later. With a last check two days ago, the check ran at launch and showed the update dialog.
- An automatic check that fails shows no dialog.
- After an update, the links `askkey` and `ak`, the skill link, and a secret stored by the old version worked, and one approval dialog appeared for the secret.
- An update that replaced the app while `askkey get` waited for approval did not disturb the command. The old process wrote the value after the approval.
- Sparkle refused a zip with one changed byte, a feed without a signature, and a feed that listed only an older build.
- **By default, Sparkle accepts a feed without a valid signature 20 days after the first failure.** With the date of the first failure set to 38 days ago, a build with the default setting offered an update from an unsigned feed. A build with `SUSignedFeedFailureExpirationInterval` = 0 refused it.
- The request for the feed contains the address, `Accept` headers, the language of the system, and the user agent `askkey/<version> Sparkle/<version>`. It contains no system profile.
- With the switch off and a last check two days ago, the app made no request at launch. The switch kept its state after a restart.
- The app replaces itself at the same path, so Homebrew finds it. With `auto_updates true`, `brew upgrade` did not install the app again after a Sparkle update, and recorded the new version. Without the Sparkle update, `brew upgrade` installed the new version. The links that the cask created worked in both cases.
