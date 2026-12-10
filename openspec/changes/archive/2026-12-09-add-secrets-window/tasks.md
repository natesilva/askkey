# Tasks

## 1. Store support for the window

- [x] 1.1 Add the window case to `Access` in `Sources/AskKeyCore/Access.swift`, add `dialog.show` to `Resources/en.lproj/Localizable.strings`, and add the key to both tests in `Tests/AskKeyCoreTests/LocalizationTests.swift`; verify with `mise run test` that the new dialog text matches the strings file and that the existing tests still pass
- [x] 1.2 Make `SecretStore` callable from a background task by adding `Sendable` conformance to the store, the `Keychain` and `Approver` protocols, and the access control closure as the compiler requires; verify with `swift build` that the package builds without concurrency errors and with `mise run test` that the store tests still pass

## 2. Window model

- [x] 2.1 Add `SecretsModel` in `Sources/askkey` with the list of rows, the selection, the failure message, and the busy flag, and write tests in `Tests/AskKeyCoreTests` that use the fake keychain and fake approver for a sorted list and for a refresh after each action; verify with `mise run test`
- [x] 2.2 Add the `add` action with name and value validation, and write tests for an added secret, an invalid name, an existing name, an empty value, and a biometry-only failure; verify with `mise run test` that nothing is stored in each failure case
- [x] 2.3 Add the `show` and `hide` actions with the timeout task, the selection change, the app deactivation, and the window close, and write tests for one approval per request, a refused dialog, and each hide event with a short timeout; verify with `mise run test`
- [x] 2.4 Add the `copy` action with an injected pasteboard writer, and write tests for a copy after approval, a copy without a dialog while the value is shown, and a refused dialog that leaves the pasteboard unchanged; verify with `mise run test`
- [x] 2.5 Add the `replace` and `delete` actions, and write tests for an approved and a refused dialog for each, and for an unchanged policy after a replace; verify with `mise run test`
- [x] 2.6 Add the rows for entries that cannot be read, and write tests for an unknown policy row and for a status 65 read that keeps replace and delete available; verify with `mise run test`

## 3. Window views

- [x] 3.1 Replace `MainView` with the split view, the sidebar list, the Setup footer row, the Add and Delete toolbar items, and the three content pane states, and change the window style in `AskKeyApp.swift`; verify by running `mise run install:dev`, opening `askkey-dev`, and checking the empty state, a populated list, the selection, and the Setup row
- [x] 3.2 Add the add sheet and the replace sheet with the secure field and its reveal toggle, the policy picker with its explanations, and the warning that names are not confidential, and add every new text to `Resources/en.lproj/Localizable.strings`; verify in the dev build that each sheet stores or rejects what it should and that no text is missing from the strings file
- [x] 3.3 Add the detail pane with the name, the policy, the Show, Copy, and Hide buttons, the Replace and Delete actions, the failure message, and the delete-only state for an unknown policy; verify in the dev build that each action shows one system dialog and that a cancelled dialog changes nothing
- [x] 3.4 Move `CommandLineToolView` and `AgentSkillView` into `SetupPage`, add the icon, the tagline, and the Add Secret button for the empty state, and confirm that no badge and no `UserDefaults` flag exist; verify in the dev build that the setup page appears while no secrets exist and from the Setup row afterwards

## 4. Documentation and full check

- [x] 4.1 Add a window section to `README.md` and add the three limits to "What askkey does not protect": a shown value can be captured, a copied value stays on the clipboard, and a process that can control the window can add a secret; verify that every step in the new section matches the dev build
- [x] 4.2 Run `mise run test`, `swift build`, and `openspec validate add-secrets-window`; verify that all three pass and that the dev build shows a working show, copy, replace, and delete for a secret

## 5. UI polish after the first run of the dev build

- [x] 5.1 Use the standard sidebar list style with a "Secrets" section and a Setup section, and remove the sidebar toggle; verify in the dev build that the system draws the separator between the panes and that the sidebar cannot be collapsed from the toolbar
- [x] 5.2 Set the navigation title to the selected secret, "Setup", or "Secrets"; verify in the dev build that the title follows the selection
- [x] 5.3 Replace the Show and Hide button with an eye button in the Value row of a grouped form, and keep Copy and Replace Value… below it; verify in the dev build that no button moves when the value is shown or hidden
- [x] 5.4 Lay out the detail pane, the setup page, and both sheets with grouped forms, and give the replace sheet's value field the default focus; verify in the dev build that no text is cut off, that the setup page needs no scrolling, and that the value field has the cursor when the replace sheet opens
- [x] 5.5 Make `scripts/bundle.sh` record the SDK version in the linked binary; verify with `otool -l` that the app binary shows the same `sdk` as `xcrun --show-sdk-version`, and in the dev build that the toolbar has the current macOS appearance and the separator between the panes runs the full height of the window
- [x] 5.6 Show the reason on the setup page when the first read of the secret list fails; verify in the dev build with an injected failure of the index read that the page names the failure
- [x] 5.7 Release the focus of the replace sheet's value field before the approval, and give the sidebar name the width of the row; verify that the approval dialog's password field has the cursor when the dialog opens, and that a selected name is not cut off while the row has room for it

## 6. Remove biometry-only

- [x] 6.1 Remove `Policy`, `Requirement`, and `SecretTable`, take the policy out of the `Keychain` protocol, `SecretStore`, `LocalApprover`, and the access control, and update the fakes and the store tests; verify with `mise run test` that the store tests pass without a policy
- [x] 6.2 Remove `--biometry-only` from `add`, print names only in `list`, update the message for an existing name and the help text, and update the command line tests; verify with `mise run test` and with `askkey-dev add --biometry-only x` that the option is rejected
- [x] 6.3 Remove the policy from the window model, the detail pane, the sheets, and `Localizable.strings`, and update the model tests; verify with `mise run test`
- [x] 6.4 Remove the policies section from `README.md`, update the window section and the limits, update the rows of `docs/security-checklist.md` that name the policy, and record the decision in `docs/platform-findings.md`; verify that every command in the README runs as written
- [x] 6.5 Run `mise run test`, `swift build`, and `openspec validate add-secrets-window --strict`; verify in the dev build that add, show, copy, replace, and delete work and that the window shows no policy

## 7. Sidebar and add sheet, second round

- [x] 7.1 Pin the Setup row to the bottom of the sidebar with a bottom inset that keeps the standard sidebar appearance; verify in the dev build that the row stays at the bottom with a long list, and that the separator and the material still come from the system
- [x] 7.2 Add a search field to the sidebar and a model test for the filter; verify in the dev build that typing filters the names and that clearing the field shows every secret
- [x] 7.3 Add the New Secret command with Command-N and the Find command with Command-F; verify in the dev build that each shortcut does its action
- [x] 7.4 Put the Name and Value rows of the add sheet in one section, give both rows the same structure, put the warning about names below the section, and reserve the width of the eye button in the Name row; verify in the dev build that the text of the two rows ends at the same place
- [x] 7.5 Use a plain `gearshape` symbol on the Setup row, centered in its panel; verify in the dev build that the row looks like the other sidebar rows
- [x] 7.6 Make the Setup footer a button instead of a list row; verify in the dev build that it shows no list selection when the Setup page is open
- [x] 7.7 Show the Delete button only while a secret is selected; verify in the dev build that the button is absent on the Setup page and on the placeholder
- [x] 7.8 Show "The request was not approved." in the window when an approval is refused; verify with the model tests for a refused show, copy, and delete
- [x] 7.9 Give the window its own wording for a name that exists and for a value that macOS cannot find, and show every other store message as a sentence; verify with the model tests that no window message names a command

## 8. Review fixes

- [x] 8.1 Show a value only if the same secret is still selected, and disable the sheet buttons while an approval is pending; verify with the model test for a selection change during the dialog
- [x] 8.2 Reload the list when the app becomes active and after a failed action, and clear the selection when the selected secret is gone; verify with the model tests for a change made outside the window
- [x] 8.3 Show and copy only UTF-8 text values, and say "This value is not text." otherwise; verify with the model test for a value that is not text
- [x] 8.4 Keep a copied value on this Mac and mark it as concealed, clear the message when a sheet opens, ignore the `profiles` link in git, use the deployment target for `LSMinimumSystemVersion`, move the stray note in `docs/platform-findings.md`, and fix the no-date rule in the design of `secret-dates-and-sorting`; verify with `mise run test` and `openspec validate`
- [x] 8.5 Share one sheet layout and one failure label between the views, and remove the lines that do nothing; verify with `mise run test` and `swift build`
- [x] 8.6 Say in both sheets that the value is kept on one line, record the limit in `README.md`, in `docs/platform-findings.md`, and in a `shortcut:` comment, and add the scenario to the spec; verify in the dev build that both sheets show the sentence
