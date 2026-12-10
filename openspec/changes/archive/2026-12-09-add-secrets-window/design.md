# Design

## Context

See `proposal.md` for the motivation and `specs/secrets-window/spec.md` for the required behavior.

The app is one executable that acts as a window when Launch Services starts it and as a command line tool otherwise (`Sources/askkey/Entry.swift`). The window is today a fixed 460 pt panel with the command line tool and agent skill sections.

`SecretStore` in `AskKeyCore` already performs every operation the window needs, and it takes `Keychain` and `Approver` protocols, so tests can replace both. `LocalApprover.approve` blocks its thread on a semaphore for up to 60 seconds. `Access.reason()` builds the dialog text from `Resources/en.lproj/Localizable.strings`, and `LocalizationTests` checks that file against the code.

The package uses Swift tools 6.0, so the compiler enforces strict concurrency.

## Goals / Non-Goals

**Goals:**

- One model holds the rules from the specs, and the views only render its state.
- The window reaches the keychain only through `SecretStore`.
- The app stores no state between launches.

**Non-Goals:**

- Keeping a value after the hide events of the spec.
- Search, sorting options, and grouping in the sidebar.
- A second approval policy. Every secret uses the standard macOS user presence check.
- A Settings scene, a menu bar item, and a first-run flag.
- Protecting a value after the window shows or copies it.

## Decisions

### An observable model behind thin views
`SecretsModel` is a `@MainActor @Observable` class in the `askkey` target. It owns a `SecretStore`, the list of rows, the selection, the shown value, the last failure message, and a busy flag. Each action (`add`, `show`, `copy`, `replace`, `delete`) calls the store, then refreshes the list. Views read the model and call its methods.

The model takes the store, a pasteboard writer, and the show timeout as parameters, so tests use the fake keychain and fake approver that `SecretStoreTests` already defines and a short timeout.

Rejected: logic inside the views. The approval rules and the hide rules could not be tested without a window.

### Store calls that approve run off the main actor
Each call that can show a dialog runs in a detached task, and the model sets its busy flag until the call returns. The views disable the action buttons while the flag is set, so a second dialog cannot start.

Under Swift 6 the compiler may reject the call from a background task, because `SecretStore`, `Keychain`, and `Approver` are not `Sendable`. In that case the protocols, the store, and the access control closure gain `Sendable` conformance. That changes no behavior.

Rejected: running the call on the main actor. The window would freeze for up to 60 seconds.

### The app comes to the front before each approval
The model calls `NSApp.activate(ignoringOtherApps: true)` before a call that approves, so the system dialog is not hidden behind other windows.

### One new Access case for the window
`Access` gains a case for a secret that the window shows or copies. `SecretStore.release` already derives the names and the dialog text from the `Access` value, so the store needs no change. The text is one string for both show and copy, for example "show this secret:\n\n%@\n\nThe value appears in the askkey window or on the clipboard". `Localizable.strings` gains `dialog.show`, and `LocalizationTests` gains the key in both of its tests.

Rejected: two texts, one for show and one for copy. They differ by one word and double the text to translate.

Rejected: the `get` text, which says that a calling program receives the value.

### The model keeps a shown value as Data
`shownValue` is `Data?`. The detail view decodes it for display in a monospaced, selectable `Text` in the Value row of a grouped form. The row ends with an eye button that shows or hides the value, which is the standard control for a secret. A text button that changes between "Show" and "Hide" changes its width and moves the buttons next to it. A task sleeps for the timeout and then clears the value. Selection change, app deactivation, window close, and the eye button cancel that task and clear the value.

macOS has no API that stops a screenshot or a screen recording, so the README states that a shown value can be captured.

### Copy writes to the general pasteboard and leaves it there
The pasteboard writer clears the general pasteboard and sets the value as a string. The window does not clear the pasteboard afterwards, because a delayed clear can remove an item that the user copied in another app. The README states that a copied value stays on the clipboard and that other processes can read it.

When the value is already shown, copy uses it and asks for no approval.

### Add and replace are sheets with grouped forms
Both sheets use a grouped `Form`, so the labels, the fields, and the section footers use the standard layout and the footers wrap instead of being cut off. The add sheet has one section with a Name row and a Value row, and the warning that names are not confidential as the footer of the section. The replace sheet has one section with the Value row. Each row is a label of fixed width and a field of fixed width, so both rows have the same structure and one style of text entry. A grouped form aligns the text of a field to the trailing edge. The leading alignment modifier has no effect there on macOS 15, so the text of the two rows is made to end at the same place: the Name row reserves the width of the eye button. In both sheets a button switches the value field between `SecureField` and `TextField`.

`defaultFocus` puts the cursor in the Name field of the add sheet and in the value field of the replace sheet. The replace sheet releases that focus before it asks for approval, because the approval dialog otherwise opens without keyboard focus in its password field.

The model validates the name with `SecretName(name)` and rejects an empty value, so the user sees the store's own wording. After a successful add, the sheet closes, the list refreshes, and the new name is selected.

### Delete has no second confirmation
The system dialog for delete already says that the action cannot be undone, and it needs Touch ID, a password, or the watch. A window alert would add a step and no protection.

### Split view layout
`MainView` becomes a `NavigationSplitView` with the standard components, so the system draws the sidebar material, the separator between the panes, and the toolbar:

- **Sidebar**: a `List` with `.listStyle(.sidebar)`, bound to one selection value. A "Secrets" section holds the rows. The list has a search field in the sidebar placement. Below a divider, a borderless button with the `gearshape` symbol opens the Setup page. The button stays at the bottom of the sidebar when the list of secrets grows. It is a button and not a list row, so it shows no list selection. The selection is an enum with a secret case and a setup case, so both kinds of rows share one selection. `.toolbar(removing: .sidebarToggle)` removes the control that collapses the sidebar, because the list has no reason to be collapsed. The name in a row takes the width of the row, because the selected row draws its name in a bold font that is wider than the width the row lays out.
- **Toolbar**: Add in the sidebar. Delete in the detail pane, and only while a secret is selected.
- **Content pane**: a grouped `Form` for the selected secret, the setup page when the Setup row is selected, or a "Select a secret" placeholder when nothing is selected. While the list is empty, the content pane shows the setup page with an Add Secret button in its header. The navigation title is the name of the selected secret, "Setup", or "Secrets".
- **Window**: a standard title bar instead of `.hiddenTitleBar`, `.windowResizability(.contentMinSize)`, a default size near 760 x 480, and a minimum size near 640 x 400. macOS reopens a window at the frame of its last session, so the default size applies only to a first launch.
- **Linked SDK version**: `scripts/bundle.sh` passes `-platform_version` with the deployment target and `xcrun --show-sdk-version` to the linker. Without it, SwiftPM links a binary that records the deployment target as its SDK version, and macOS draws the window with the appearance of macOS 15: no Liquid Glass toolbar, and the separator between the panes stops below the title bar.

### Keyboard shortcuts
The app menu has a New Secret command with Command-N and a Find command with Command-F. New Secret sets the add flag of the model, which presents the add sheet. Find moves the focus to the search field of the sidebar. The model holds the add flag, so the menu command and the toolbar button open the same sheet.

### The window has its own wording for failures
The store writes its messages for the command line, where a message can name a command. The model replaces three of them before the window shows them: a refused approval, a name that exists, and a value that can no longer be read. The other store messages are turned into sentences with a capital letter and a final period.

### The setup page reuses the two existing views
`CommandLineToolView` and `AgentSkillView` become the rows of two sections of a grouped `Form`. A compact header above the form holds the icon, the name, the tagline, and the Add Secret button when the list is empty. The page has no badge and reads no `UserDefaults`.

### Rows for entries that cannot be read
When a read fails with status 65, the model keeps the message, and the detail keeps Replace and Delete available, because `replace` repairs an interrupted add.

### One approval method
The store keeps no policy. Every protected item is created with `.userPresence`, every approval is evaluated with `.userPresence`, and the index item holds only the name. `Policy`, `Requirement`, and `SecretTable` are removed, and `SecretStore.list()` returns names.


## Risks / Trade-offs

- [A shown value can be captured by a screenshot, a screen recording, or a process with Accessibility permission] -> The value hides after 30 seconds, on selection change, on app deactivation, and on window close. The README states the limit.
- [A copied value stays on the clipboard, where other processes can read it] -> The README states the limit. The window does not clear the clipboard.
- [A blocking approval on the main thread freezes the window for up to 60 seconds] -> The calls run off the main actor, and the buttons are disabled while one is pending.
- [The system dialog appears behind other windows] -> The app activates before each approval.
- [The compiler rejects the store call from a background task] -> `Sendable` conformance is added to the protocols, the store, and the access control closure.
- [The window holds values in memory, and an older signed build keeps its keychain access] -> The model holds a value only while it is shown, logs no value, and writes no value to disk.
- [A process that can control the window can add a secret under a name, as with the command line] -> The README keeps the existing limit for `add`.

## Migration Plan

The keychain layout does not change. The index items keep their data, which this build ignores. A rollback is a revert of the `Sources/askkey` views to the previous `MainView` and of the store to the policy.
