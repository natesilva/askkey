# secret-backup Specification

## Purpose

Lets a user carry every stored secret from one Mac, Mac volume, or user account to another in one passphrase-encrypted disk image that any Mac can open.


## Requirements

### Requirement: Export writes one encrypted disk image
`askkey export FILE` SHALL write every secret into a passphrase-encrypted disk image in the standard macOS format, one payload file holding a format version and every name, value, creation date, and modification date. Dates SHALL use ISO 8601 with fractional seconds. FILE without an extension SHALL get .dmg added, and the written name SHALL appear equally in the dialog, the already-exists error, and the report. askkey SHALL write nothing when askkey lists no secrets or when the written name already exists.

#### Scenario: Successful export
- **WHEN** the user runs `askkey export secrets.dmg` with two secrets stored
- **THEN** askkey writes the file and prints that it exported two names

#### Scenario: Name without .dmg
- **WHEN** the user runs `askkey export secrets`
- **THEN** askkey writes `secrets.dmg` and prints that name in the report

#### Scenario: File already exists
- **WHEN** the user runs `askkey export existing.dmg` and `existing.dmg` exists
- **THEN** askkey fails with status 64 and does not change that file

#### Scenario: No secrets
- **WHEN** askkey lists no secrets and the user runs `askkey export out.dmg`
- **THEN** askkey fails with status 64 and does not create `out.dmg`

#### Scenario: Recoverable without askkey
- **WHEN** a Mac without askkey opens the exported image with the export passphrase
- **THEN** the payload file appears and can be read

#### Scenario: Date without fractional seconds
- **WHEN** a payload holds the date `2026-12-11T10:00:00Z`
- **THEN** askkey fails with status 64 and stores nothing

### Requirement: The export passphrase comes from a hidden prompt
`askkey export` SHALL read the passphrase from a hidden prompt, typed twice, and SHALL reject a mismatch, an empty, short, or terminal-limit-length passphrase with status 64. The passphrase SHALL reach the tool as its exact typed bytes, so the same passphrase typed again in Finder opens the file. askkey MUST NOT accept it as an argument, from standard input, or an environment value, and SHALL pass it through a pipe. Without a terminal, `askkey export` SHALL fail before any prompt.

#### Scenario: Typing mistake
- **WHEN** the two passphrase entries differ
- **THEN** askkey fails with status 64 and does not create the file

#### Scenario: Too short
- **WHEN** the user types a 6-character passphrase twice
- **THEN** askkey fails with status 64 and does not create the file

#### Scenario: Limit-length passphrase
- **WHEN** the typed passphrase fills the terminal line limit
- **THEN** askkey fails with status 64 and does not create the file

#### Scenario: Piped call
- **WHEN** a script pipes input into `askkey export out.dmg` without a terminal
- **THEN** askkey fails with status 69 and does not create the file

### Requirement: Export requires the standard approval
`askkey export` SHALL require one approval dialog before it writes anything, one that states how many secrets it will export and the file that will hold their values under the passphrase. The dialog MUST NOT depend on naming every secret, so a set of any size exports with the same dialog shape. A refusal or a time limit SHALL end the export without a file.

#### Scenario: Approved export
- **WHEN** the user runs `askkey export out.dmg` and approves
- **THEN** the dialog states the number of secrets and the file before the file is written

#### Scenario: Refused export
- **WHEN** the user refuses the export dialog
- **THEN** askkey fails and does not create the file

### Requirement: The export file allows only its owner
askkey SHALL create FILE so that only the user who ran the command can read or change it, before any secret bytes reach the file.

#### Scenario: Permissions
- **WHEN** askkey finishes `askkey export out.dmg`
- **THEN** `out.dmg` is readable and changeable only by the user who ran the command

### Requirement: The export file records dates
The export file SHALL carry each secret's name, value, creation date, and modification date. askkey SHALL print these dates in the report that ends a successful export.

#### Scenario: Dates in the report
- **WHEN** `askkey export out.dmg` finishes
- **THEN** the report lists each name with its creation and modification dates

### Requirement: The export file is written all at once
askkey SHALL hold the file content in memory until every input is collected and approved, and SHALL make the file visible only when the content is complete. Before it writes, askkey SHALL remove staging folders that interrupted runs left beside the destination, and SHALL name in its report any staging folder it cannot remove. If the write stops early, the user SHALL find either the complete file or no file.

#### Scenario: Interrupted write
- **WHEN** an export stops before the file is complete
- **THEN** the user finds no usable partial file at FILE

#### Scenario: Staging from an interrupted run
- **WHEN** an earlier export left a staging folder beside the destination and the user runs `askkey export` again
- **THEN** askkey removes that folder before it writes

### Requirement: Import validates before it stores
`askkey import FILE` SHALL mount FILE with the passphrase, SHALL validate the format version, every name against the name rules, and every value against the single-line text rule before it stores anything, and SHALL store nothing when the file structure or any record is not valid. askkey SHALL fail with status 64 when the payload is missing, unreadable, or of an unknown version, and with status 65 when the image does not mount or the passphrase does not open it.

#### Scenario: Image without the payload
- **WHEN** the user runs `askkey import wrapper.dmg` on a disk image that holds no askkey payload
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Not an image
- **WHEN** the user runs `askkey import other.dmg` on a file that does not mount as a disk image
- **THEN** askkey fails with status 65 and stores nothing

#### Scenario: Bad record
- **WHEN** the file holds a name that breaks the name rules
- **THEN** askkey fails with status 64 and stores nothing, even when other records are valid

askkey SHALL report the hdiutil failure without including hdiutil warning lines before the failure detail.

#### Scenario: hdiutil prints a warning and an error
- **WHEN** hdiutil writes a deprecation warning and then an error
- **THEN** the error message includes the error and omits the warning

### Requirement: Import accepts only askkey's image
`askkey import` SHALL refuse with status 64 and store nothing when the image is already attached, when the attached image is not an encrypted image, or when the payload entry is a symbolic link. A payload file that holds the same name twice SHALL be invalid with status 64. askkey SHALL detach the image by its device, and SHALL treat a failed detach after reading the payload as an error before anything is stored.

#### Scenario: Unencrypted image
- **WHEN** the payload sits inside a disk image without encryption
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Payload entry is a link
- **WHEN** the mounted volume holds a symbolic link where the payload should be
- **THEN** askkey fails with status 64 and does not read through the link

#### Scenario: A name twice
- **WHEN** the payload holds the same name in two records
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Already attached
- **WHEN** the image is attached, for example by opening it in Finder
- **THEN** askkey refuses with status 64 while it stays attached

### Requirement: The import passphrase comes from a hidden prompt
`askkey import` SHALL read the passphrase from a hidden prompt once, MUST NOT accept it as an argument, from standard input, or an environment value, and SHALL pass it through a pipe. A passphrase at the terminal input limit SHALL be refused with status 64. Without a terminal, `askkey import` SHALL fail before any prompt, and a passphrase that does not open the file SHALL store nothing.

#### Scenario: Wrong passphrase
- **WHEN** the user types a passphrase that does not open the file
- **THEN** askkey fails with status 65 and stores nothing

#### Scenario: Right passphrase
- **WHEN** the user types the export passphrase
- **THEN** askkey continues to the restore step

#### Scenario: Not a terminal for the import prompt
- **WHEN** a script pipes input into `askkey import out.dmg` without a terminal
- **THEN** askkey fails with status 69 before any prompt

#### Scenario: Limit-length passphrase
- **WHEN** the typed passphrase fills the terminal line limit
- **THEN** askkey fails with status 64 before mounting

### Requirement: Import restores with fresh protection
`askkey import` SHALL create each secret with the same protection that `askkey set` uses on the machine it runs on. The import MUST NOT need one dialog per secret: after its one approval, askkey SHALL store every record with no further dialogs. askkey SHALL keep each name's index entry and value item consistent: a name removed or newly added while the approval is open leaves no unlisted value, and such records SHALL be reported for a re-run.

#### Scenario: Restore on a new Mac
- **WHEN** the user runs `askkey import out.dmg` on a Mac that has none of the exported names and approves the restore dialog
- **THEN** each secret is stored with new protection and no further dialog appears

#### Scenario: Restore over an existing name
- **WHEN** the file holds a name that exists on this Mac and the user approves the restore dialog
- **THEN** the stored value becomes the imported value

#### Scenario: Name removed while the approval was open
- **WHEN** the user removes a secret while the import approval is open and then approves
- **THEN** the removed name is reported for a re-run and no value is stored without an index entry

### Requirement: Import requires one approval before it stores
`askkey import` SHALL require one approval dialog before it stores anything, one that states the number of secrets the file holds, names the secrets it will replace (as many names as fit in the dialog, followed by how many more there are), and says that the old values are lost. A refusal SHALL store nothing and end the import with status 77.

#### Scenario: Approved restore
- **WHEN** the user approves the restore dialog
- **THEN** every record is stored with no further dialog

#### Scenario: Refused restore
- **WHEN** the user refuses the restore dialog
- **THEN** askkey stores nothing and exits 77

#### Scenario: Many replacements
- **WHEN** the replaced names do not all fit in the dialog
- **THEN** the dialog lists whole names up to the limit followed by the count of the remaining ones

### Requirement: Import reports the outcome
`askkey import` SHALL print, when it finishes, each name restored with the dates from the file, and each name that a failed write left unrestored, with the reason. askkey SHALL exit 0 when the approval was granted and the run completed, 77 when the approval was refused, 65 when it could not open the file, and 64 when validation failed.

#### Scenario: Report
- **WHEN** the import restores one name and one write fails for another name
- **THEN** the report names both outcomes with their dates and reason

#### Scenario: Exit statuses
- **WHEN** the user refuses the restore dialog
- **THEN** askkey exits 77 and stores nothing

### Requirement: Import tolerates an interrupted run
If `askkey import` stops after it stored some secrets, the stored secrets SHALL remain, and a re-run SHALL restore the rest. The re-run SHALL name the names that are now present among the replaced names in its one approval and restore them in place.

#### Scenario: Re-run after interruption
- **WHEN** an import stopped after two secrets were stored and the user runs the same command again
- **THEN** the remaining names are restored and the two stored names follow the replace path

### Requirement: Help text warns about password resets
The help for `export` and `import` SHALL say that a password reset done outside System Settings empties the data protection keychain, that every app's items in it are lost, and that the export file is then the only copy of the secrets. The README SHALL carry the same warning with a recovery guide that says which failures Time Machine covers and which only the export file covers, and that gives the steps to open the exported image on a Mac without askkey.

#### Scenario: Export help
- **WHEN** the user runs `askkey export --help`
- **THEN** the output carries the password-reset warning

#### Scenario: Recovery guide
- **WHEN** the user reads the README
- **THEN** it says which failures a Time Machine restore covers and which only the export file covers
