# Proposal

## Why

askkey can be used only from a terminal. A user who wants to see which secrets exist, add one, or remove one must know the commands. A window that lists the secrets and offers add, view, replace, and delete makes the app usable without the terminal.

The biometry-only policy is a second approval path with its own rules: a policy stored for each secret, entries that a build does not recognize, a delete path that accepts any fingerprint, and a fingerprint change that makes a secret unreadable. The window would have to present all of that. askkey delegates approval to macOS, so one approval method is enough.

## What Changes

- Replace the fixed 460 pt setup panel with a resizable two-column window: a sidebar that lists secret names, and a content pane that shows the selected secret.
- List secret names with no approval dialog, as `askkey list` does. The list has a search field.
- Add a secret from the window. The form has one name field and one secure value field with a reveal toggle. Adding needs no approval, as `askkey add` does.
- View a secret in the window after one approval. The value is shown on screen and can be copied to the clipboard. The screen copy hides itself again.
- Replace the value of a secret after one approval.
- Delete a secret after one approval.
- Keep delete and replace available for an entry whose value can no longer be read.
- Move the command line tool and agent skill sections to a Setup page. The window shows that page in the content pane whenever no secrets exist, with an Add Secret button above it. A Setup row at the bottom of the sidebar opens the same page later. The page has no badge, and the app stores no first-run flag.
- Add an approval dialog text for the window, because the `get` text says that a calling program receives the value, and a window has no calling program.
- Offer the keyboard shortcuts Command-N for a new secret and Command-F for the search field.
- Remove the biometry-only policy from the store, the command line tool, and the window. Every secret uses the standard macOS user presence check, and `askkey list` prints names only.

Out of scope:

- Renaming a secret. `SecretStore` has no rename, and a rename would need a read approval, a delete approval, and an add.
- A Settings window and a menu bar item.

## Capabilities

### New Capabilities

- `secrets-window`: the app window for listing, adding, viewing, replacing, and deleting secrets, and the Setup page that the window shows when no secrets exist.

### Modified Capabilities

- `secret-access`: the dialog text for a value that the window shows on screen, and one approval method for every secret.
- `secret-storage`: the policy is removed, so every secret uses the standard macOS user presence check.

## Impact

- `Sources/askkey`: `MainView.swift` becomes the split view; new views for the sidebar, the detail pane, the add form, and the Setup page; `AskKeyApp.swift` window style and commands.
- `Sources/AskKeyCore`: a new `Access` case for the window dialog text; `Policy.swift` and `SecretTable.swift` are removed; the `Keychain` protocol, `SecretStore`, `Approver`, and the access control lose the policy.
- `Sources/askkey`: `add` loses `--biometry-only`, and `list` prints names only.
- `Resources/en.lproj/Localizable.strings`: one new dialog text and the new window texts.
- `Tests/AskKeyCoreTests`: the new dialog text in `LocalizationTests`, and tests for the window logic with a fake keychain and a fake approver.
- `README.md`: a section about the window, and the removal of the policies section.
- No new dependencies. The release and development builds keep their separate stores, so each window lists only the secrets of its own build.
