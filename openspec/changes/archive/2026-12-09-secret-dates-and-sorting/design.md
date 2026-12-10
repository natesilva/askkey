# Design

## Context

See `proposal.md` for the motivation and the specs for the required behavior.

Each secret is two keychain items: the value item with `.userPresence`, and the index item without access control. `SecretStore.replace` deletes the value item and adds a new one, and it does not touch the index item. An index item is therefore written once, when the secret is added.

`docs/platform-findings.md` records three facts from the development build on 2026-12-09:

- `SecItemUpdate` on the value item fails with -25308 when the context forbids interaction, and succeeds with an evaluated context. The new value reads back with the same context.
- `SecItemUpdate` on the index item succeeds with no context.
- The index item carries a creation date and a modification date. An update that changes its data moves the modification date and leaves the creation date.

The dates of the value item cannot be read without an approval, so the window can use only the dates of the index item.

The `secrets-window` spec was archived with the change `add-secrets-window` before this change is applied.

## Goals / Non-Goals

**Goals:**

- A replace writes the value item once, so an interruption cannot leave a listed name without a value.
- The window shows the dates that the keychain keeps, and stores nothing between launches except the sort choice.

**Non-Goals:**

- Recording when a secret was read.
- Changing the output of `askkey list`.
- Sorting or grouping in the command line.

## Decisions

### Replace updates the value item in place
The `Keychain` protocol gains a method that updates the value of a protected item with an evaluated context and answers whether it updated an item. `SecretStore.replace` approves, then updates. If no item was updated, it adds the value item, which keeps the repair of a secret whose value macOS cannot find. If the update fails for any other reason, the store reports the error and the old value stays.

Rejected: delete and add. An interruption between the two calls leaves a listed name without a value, and a failed add loses the old value.

### The index item is updated after the value
The index update runs after the new value is stored. If the process stops between the two, the value is replaced and the index date is one replacement behind. A failure of the index update does not fail the replacement, because the new value is already stored.

### The index data changes on every write
The keychain moved the modification date when the data changed. Whether it moves the date when the data is the same is not tested. The index data is therefore the time of the last write to the value, in ISO 8601 format, instead of the fixed marker, so that every write changes the data. The window reads the dates from the keychain attributes and not from the data.

### Dates come from the attributes of the index item
`DataProtectionKeychain.index()` returns the name, the creation date, and the modification date of each index item. `SecretStore.list()` returns them as one value per secret, still ordered by name. The window sorts.

### The sort lives in the model and in UserDefaults
`SecretsModel` holds a sort field and a direction. It reads them from `UserDefaults` when it is created and writes them on every change. A stored value that the app does not know falls back to name ascending. The tests use a `UserDefaults` suite of their own.

### The sidebar groups by calendar day
The model builds the groups: Today, Yesterday, This Week for the earlier days of the current calendar week, and Earlier. In ascending order the groups are reversed. A heading with no rows is omitted. A secret without the date that sorts the list comes at the end of the list in both directions. The model keeps the time of the last reload and builds the groups from it, so a reload on a new day moves the rows to the right headings. It also reloads when the calendar day changes, for a window that stays in front over midnight.

### The sort control is a menu in the sidebar toolbar
A menu with the `arrow.up.arrow.down` symbol sits before the add button in the sidebar toolbar. It holds two inline pickers, one for the field and one for the direction. Its help text is "Sort".

On macOS 15 the column width modifier has no effect on a sidebar whose content is a `VStack`, so the sidebar is about 140pt wide and two toolbar items fall into the overflow menu. A frame with the same bounds on the `VStack` gives a 200pt sidebar, where both items fit. The modifier stays for macOS 26 and later, where it sets the 240pt width.

### The detail pane shows the dates in a section
A section with a Created row and a Modified row follows the Value section. Each date is shown as a date and a time. A row whose date is missing is omitted, and the section is omitted when both dates are missing.

## Risks / Trade-offs

- [The in-place update was tested on one Mac and one macOS version] -> The store adds the value item when no item was updated, and it reports an error with the old value intact when the update fails for another reason.
- [The modification date is only as accurate as the clock of the Mac] -> Accepted. The dates are informational.
- [A process that can write the index item can forge the dates] -> Accepted. The index has no access control, and no decision depends on the dates.
- [The sort choice is the first state that the app stores between launches] -> A stored value that the app does not know falls back to name ascending.

## Migration Plan

No data migration. An index item keeps its marker data until the next replacement. A rollback is a revert of the code.
