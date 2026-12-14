# secrets-window Specification

## Purpose

The askkey app window, where a user lists, adds, views, replaces, and deletes secrets without a terminal, and where the window shows the setup steps while no secrets exist.

## Requirements

### Requirement: The window lists secrets
The window SHALL show the name of every secret of its own build, in the order that the sort control sets. Listing SHALL NOT show an approval dialog or any value.

#### Scenario: Secrets exist
- **WHEN** the window opens and the store has secrets
- **THEN** the sidebar shows each name, and no approval dialog appears

#### Scenario: A secret of another build
- **WHEN** a secret exists only in the store of another build
- **THEN** the window does not list it

#### Scenario: Changed outside the window
- **WHEN** a secret is added or deleted while the window is open and the user returns to the window
- **THEN** the sidebar shows the current list

### Requirement: The list of secrets can be searched
The window SHALL offer a search field that shows only the secrets whose name contains the typed text, ignoring case. An empty field SHALL show every secret.

#### Scenario: Matching names
- **WHEN** the user types `test` in the search field
- **THEN** the sidebar shows only the secrets whose name contains `test` or `TEST`

#### Scenario: No match
- **WHEN** the user types text that no name contains
- **THEN** the sidebar shows no secret and says that there are no results

#### Scenario: Field cleared
- **WHEN** the user clears the search field
- **THEN** the sidebar shows every secret again

### Requirement: The window offers keyboard shortcuts
The window SHALL offer a New Secret command with the keyboard shortcut Command-N, and a Find command with the keyboard shortcut Command-F. New Secret SHALL open the add form. Find SHALL move the keyboard focus to the search field.

#### Scenario: New secret
- **WHEN** the user presses Command-N
- **THEN** the add form opens

#### Scenario: Find
- **WHEN** the user presses Command-F
- **THEN** the keyboard focus moves to the search field

### Requirement: The window adds a secret
The window SHALL offer a form with a name and a value. The value field SHALL hide what the user types, and a control SHALL show the typed value. A value that is not valid UTF-8 text or that contains a line break or a NUL character SHALL be rejected: the window says that the value must be single-line text, and stores nothing. Adding SHALL NOT show an approval dialog.

#### Scenario: Added
- **WHEN** the user enters a valid unused name and a non-empty value, and saves
- **THEN** the window stores the secret and lists the name, and no approval dialog appears

#### Scenario: Invalid name
- **WHEN** the user saves a name that is empty, starts with a digit, or contains a character outside ASCII letters, digits, and `_`
- **THEN** the window says why the name is invalid, and stores nothing

#### Scenario: Name with a separator
- **WHEN** the user saves a name that contains `.`, `/`, or `-`
- **THEN** the window says why the name is invalid, and stores nothing

#### Scenario: Name exists
- **WHEN** the user saves a name that already exists
- **THEN** the window says that the name exists, and the stored value does not change

#### Scenario: Empty value
- **WHEN** the user saves with an empty value
- **THEN** the window says that the value is empty, and stores nothing

#### Scenario: Multi-line value
- **WHEN** the user pastes text with line breaks into the value field
- **THEN** the field keeps one line, and the form says that line breaks are not kept

#### Scenario: Value that is not single-line text
- **WHEN** the user saves a value that contains a line break or a NUL character
- **THEN** the window says that the value must be single-line text, and stores nothing

### Requirement: The add form warns that names are not confidential
The add form SHALL say that any process can see secret names, so a name must not contain secret data.

#### Scenario: Add form
- **WHEN** the add form opens
- **THEN** it shows the warning next to the name field

### Requirement: The window shows a value after approval
The window SHALL show the value of the selected secret on screen only after one approval.

#### Scenario: Approved
- **WHEN** the user chooses to show the value and approves the dialog
- **THEN** the window shows the value on screen

#### Scenario: Refused
- **WHEN** the user chooses to show the value and cancels the dialog
- **THEN** the window shows no value and says that the request was not approved

#### Scenario: Each request shows a dialog
- **WHEN** the user shows the value, hides it, and shows it again
- **THEN** the window shows a new approval dialog for each request

#### Scenario: Selection changes during the dialog
- **WHEN** the user asks to show a value, selects another secret while the dialog is open, and then approves
- **THEN** the window shows no value

### Requirement: The window shows and copies only text values
The window SHALL show and copy a value only if the value is text in UTF-8. If it is not, the window SHALL say that the value is not text, SHALL show no value, and SHALL leave the clipboard unchanged.

#### Scenario: Value is not text
- **WHEN** the user asks to show or copy a value that is not UTF-8 text and approves the dialog
- **THEN** the window says that the value is not text, shows no value, and leaves the clipboard unchanged

### Requirement: The window hides a shown value
The window SHALL hide a shown value again after 30 seconds, when the user selects another secret, when the window closes, and when the app is no longer active.

#### Scenario: Timeout
- **WHEN** the user shows a value and does nothing for 30 seconds
- **THEN** the window hides the value

#### Scenario: Selection changes
- **WHEN** a value is shown and the user selects another secret
- **THEN** the window hides the value

#### Scenario: App becomes inactive
- **WHEN** a value is shown and the user switches to another app
- **THEN** the window hides the value

### Requirement: The window copies a value after approval
The window SHALL copy the value of the selected secret to the clipboard only after one approval. When the value is already shown, the copy SHALL need no new approval.

#### Scenario: Copied
- **WHEN** the user chooses to copy the value and approves the dialog
- **THEN** the clipboard holds the value, and the window does not show the value on screen

#### Scenario: Copied while shown
- **WHEN** the value is shown and the user chooses to copy it
- **THEN** the clipboard holds the value, and no approval dialog appears

#### Scenario: Refused
- **WHEN** the user chooses to copy the value and cancels the dialog
- **THEN** the clipboard is unchanged

### Requirement: The window replaces a value after approval
The window SHALL replace the value of a secret only after one approval. A refused dialog SHALL leave the stored value as it was.

#### Scenario: Replaced
- **WHEN** the user enters a new non-empty value, saves, and approves the dialog
- **THEN** the new value is stored

#### Scenario: Refused
- **WHEN** the user enters a new value, saves, and cancels the dialog
- **THEN** the stored value does not change

### Requirement: The window deletes a secret after approval
The window SHALL delete the selected secret only after one approval. A refused dialog SHALL leave the secret in the list.

#### Scenario: Deleted
- **WHEN** the user chooses to delete the selected secret and approves the dialog
- **THEN** the window no longer lists the name

#### Scenario: Refused
- **WHEN** the user chooses to delete the selected secret and cancels the dialog
- **THEN** the window still lists the name

### Requirement: Entries that cannot be read stay deletable
When a value can no longer be read, the window SHALL say so and SHALL keep delete and replace available.

#### Scenario: Value no longer readable
- **WHEN** the user asks to show a value and the store reports that it can no longer be read
- **THEN** the window says so and keeps delete and replace available

### Requirement: The window shows failures and changes nothing
When an action fails, the window SHALL show the reason and SHALL leave the stored secrets as they were.

#### Scenario: Approval not possible
- **WHEN** the user asks to show a value while the screen is locked
- **THEN** the window says that approval is not possible, and shows no value

### Requirement: The setup page fills the window while no secrets exist
While the store has no secrets, the window SHALL show the setup page in the content pane, with a control that opens the add form above the page.

#### Scenario: First launch
- **WHEN** the window opens and the store has no secrets
- **THEN** the content pane shows the command line tool section, the agent skill section, and a control that opens the add form

#### Scenario: Last secret deleted
- **WHEN** the user deletes the last secret
- **THEN** the content pane shows the setup page again

### Requirement: The setup page is reachable later
The window SHALL offer a Setup row at the bottom of the sidebar, below the list of secrets, that shows the same setup page. The row SHALL stay at the bottom when the list grows. The row SHALL NOT show a badge, and the app SHALL NOT store a flag that records whether the user saw the page.

#### Scenario: Secrets exist
- **WHEN** secrets exist and the user selects the Setup row
- **THEN** the content pane shows the setup page

#### Scenario: A long list
- **WHEN** the list of secrets is longer than the sidebar and scrolls
- **THEN** the Setup row stays visible at the bottom of the sidebar

#### Scenario: No reminder
- **WHEN** the user leaves the command line tool or an agent skill uninstalled and reopens the window
- **THEN** the window opens on the secrets list, and the Setup row shows no badge

### Requirement: The detail pane shows the dates of a secret
The window SHALL show the creation date and the modification date of the selected secret in the detail pane. The sidebar rows SHALL show names only.

#### Scenario: Secret selected
- **WHEN** the user selects a secret
- **THEN** the detail pane shows its creation date and its modification date

#### Scenario: Date missing
- **WHEN** the keychain returns no creation date or no modification date for the selected secret
- **THEN** the detail pane omits that date

### Requirement: The list of secrets can be sorted
The window SHALL offer a sort control with the fields Name, Created, and Modified, each in ascending or descending order. The window SHALL remember the choice between launches.

#### Scenario: Sort by name
- **WHEN** the user sorts by name in ascending order
- **THEN** the sidebar lists the secrets from the first name to the last name

#### Scenario: Sort by modification date
- **WHEN** the user sorts by modified in descending order
- **THEN** the sidebar lists the secret with the latest modification date first

#### Scenario: Date missing
- **WHEN** the keychain returns no creation date for any secret
- **THEN** the sort control offers no Created field

#### Scenario: Remembered
- **WHEN** the user chooses a sort, quits the app, and opens it again
- **THEN** the same sort is in effect

### Requirement: A list sorted by date is grouped by time
When the list is sorted by a date, the window SHALL group the rows under the headings Today, Yesterday, This Week, and Earlier, and SHALL omit a heading with no rows. A list sorted by name SHALL have no headings.

#### Scenario: Sorted by modification date
- **WHEN** the user sorts by modified
- **THEN** the sidebar shows the time headings, each with the secrets that belong to it

#### Scenario: Sorted by name
- **WHEN** the user sorts by name
- **THEN** the sidebar shows one list without headings
