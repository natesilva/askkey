# Tasks

## 1. Spec dependency

- [x] 1.1 After `add-secrets-window` is archived, add a MODIFIED block for "The window lists secrets" to `specs/secrets-window/spec.md` that says the sidebar shows the names in the order that the sort control sets; verify with `openspec validate secret-dates-and-sorting --strict` that the change is valid and that `openspec/specs/secrets-window` exists

## 2. Store: replace in place and index dates

- [x] 2.1 Add a method that updates the value of a protected item with an evaluated context to the `Keychain` protocol and `DataProtectionKeychain`, change `SecretStore.replace` to approve, update in place, add the value item when none was updated, and then update the index item; update the fakes and the store tests for an updated value, a missing value item, a refused replace, and an index update after the value; verify with `mise run test`
- [x] 2.2 Write the time of the last value write into the index item data in `DataProtectionKeychain`; verify with `mise run test` that the fakes see the new data on add and on replace
- [x] 2.3 Return the creation date and the modification date from `DataProtectionKeychain.index()` and from `SecretStore.list()`; update the fakes and the store tests; verify with `mise run test` that the list stays ordered by name and carries both dates
- [x] 2.4 Check in the development build that a replaced secret has a new modification date on its index item, with a temporary command that creates a test secret, replaces its value with an approved context, prints both dates, and deletes the secret; verify that the modification date moved and the creation date did not, then remove the temporary command and reinstall the development build

## 3. Window: dates, sort, and grouping

- [x] 3.1 Carry the dates in `SecretsModel`, add the sort field and direction with `UserDefaults` persistence, and build the groups; write model tests for each sort order, the group headings, the remembered sort with a throwaway `UserDefaults` suite, an unknown stored value, and missing dates; verify with `mise run test`
- [x] 3.2 Add the sort menu to the sidebar toolbar, show the groups as sections, and add the dates section to the detail pane, with every new text in `Resources/en.lproj/Localizable.strings`; verify in the dev build that each sort order and each group heading appears, that the dates show in the detail pane, and that the sort is still in effect after a restart
- [x] 3.3 Update the window section of `README.md` with the sort control, the grouping, and the dates; verify that every step in the section matches the dev build

## 4. Full check

- [x] 4.1 Run `mise run test`, `swift build`, and `openspec validate secret-dates-and-sorting --strict`; verify that all three pass, and in the dev build that `askkey add --replace` and Replace Value still work with one approval each

## 5. Review fixes

- [x] 5.1 Build the group headings from the time of the last reload, and reload when the calendar day changes; verify with the model test that moves the clock and checks the headings
- [x] 5.2 Use an in-memory settings store in the model tests, and delete the preference files that earlier test runs left in `~/Library/Preferences`; verify that a test run adds no file
- [x] 5.3 Fix the first day of the week in the grouping test and write the four headings directly; verify that the test build has no warning
