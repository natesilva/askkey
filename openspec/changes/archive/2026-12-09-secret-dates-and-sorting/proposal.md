# Proposal

## Why

The window shows only names. A user cannot tell which secrets are old. The keychain already keeps a creation date and a modification date for every item. Showing those dates and letting the user sort and group the list by them makes old secrets easy to find.

## What Changes

- The detail pane of the window shows the creation date and the modification date of the selected secret. The sidebar rows show names only.
- When the value of a secret is replaced, by `askkey add --replace` or by Replace Value in the window, askkey updates the value item in place with the approved context, and then updates the index item of the secret. The modification date of the index item is then the time of the replacement. Without the index write, the index item is never changed after it is created, and the two dates are the same for every secret.
- An interrupted replace can no longer leave a listed name without a value, because the value is no longer deleted and added again. Replace Value still recreates a value that macOS cannot find.
- Add a sort control to the sidebar toolbar, next to the add button. It offers Name, Created, and Modified, each ascending or descending. The choice is remembered between launches.
- When the list is sorted by a date, the sidebar groups the rows under time headings, as the Passwords app does: Today, Yesterday, This Week, and Earlier. A sort by name shows a flat list.
- Both dates come from the index item, which has no access control. The change checks that the keychain returns both attributes for askkey's items. If one is missing, its sort and its row in the detail pane are left out.

Out of scope:

- Recording when a secret was last read.
- Deleting several secrets at once.
- Renaming a secret.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `secret-storage`: replacing a value updates the value item in place and updates the index item, so that its modification date records the replacement.
- `secrets-window`: the dates in the detail pane, the sort control, the grouping by time, and the remembered sort.

## Impact

- `Sources/AskKeyCore`: `SecretStore.replace` updates the value item in place with the approved context and then updates the index item; `SecretStore.list()` returns the creation date and the modification date of each index item; the `Keychain` protocol and `DataProtectionKeychain` gain the update and read the date attributes.
- `Sources/askkey`: the model sorts and groups; the sidebar gets the sort control and the sections; the detail pane gets the dates; `UserDefaults` keeps the sort. `askkey list` still prints names only.
- `Tests/AskKeyCoreTests`: store tests for the dates and for the update on replace, and model tests for sorting and grouping.
- `README.md`: the window section.
- The app now stores one preference between launches: the sort.
- The window part depends on `add-secrets-window`. That change holds the `secrets-window` spec and must be archived before this change is applied.
