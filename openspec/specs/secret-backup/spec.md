# secret-backup Specification

## Purpose

Lets a user carry every stored secret from one Mac, Mac volume, or user account to another in one passphrase-encrypted Apple Encrypted Archive that a Mac without askkey can decrypt with the `aea` tool.

## Requirements

### Requirement: The export passphrase comes from a hidden prompt
`askkey export` SHALL read the passphrase from a hidden prompt, typed twice, and SHALL reject a mismatch, an empty, short (fewer than 8 characters), longer than 256 bytes, or non-UTF-8 passphrase with status 64. The passphrase SHALL reach the archive as its exact typed text, except that askkey SHALL append the fixed text `.askkey-backup` when the passphrase has fewer than 20 bytes, because the archive framework refuses a shorter password. `aea decrypt` with the typed passphrase (plus that text when it applies) opens the file. askkey MUST NOT accept it as an argument, from standard input, or an environment value, and MUST NOT pass it to another process. Without a terminal, `askkey export` SHALL fail before any prompt.

#### Scenario: Typing mistake
- **WHEN** the two passphrase entries differ
- **THEN** askkey fails with status 64 and does not create the file

#### Scenario: Too short
- **WHEN** the user types a 6-character passphrase twice
- **THEN** askkey fails with status 64 and does not create the file

#### Scenario: Limit-length passphrase
- **WHEN** the typed passphrase fills the terminal line limit
- **THEN** askkey fails with status 64 and does not create the file

#### Scenario: Too long
- **WHEN** the typed passphrase is 257 bytes long
- **THEN** askkey fails with status 64 and does not create the file

#### Scenario: Short passphrase
- **WHEN** the user types a 10-character passphrase twice
- **THEN** askkey writes the file, and `aea decrypt` opens it with the passphrase followed by `.askkey-backup`

#### Scenario: Passphrase that is not UTF-8
- **WHEN** the typed passphrase holds bytes that are not valid UTF-8
- **THEN** askkey fails with status 64 and does not create the file

#### Scenario: Piped call
- **WHEN** a script pipes input into `askkey export out.aea` without a terminal
- **THEN** askkey fails with status 69 and does not create the file

### Requirement: Export requires the standard approval
`askkey export` SHALL require one approval dialog before it writes anything, one that states how many secrets it will export and the file that will hold their values under the passphrase. The dialog MUST NOT depend on naming every secret, so a set of any size exports with the same dialog shape. A refusal or a time limit SHALL end the export without a file.

#### Scenario: Approved export
- **WHEN** the user runs `askkey export out.aea` and approves
- **THEN** the dialog states the number of secrets and the file before the file is written

#### Scenario: Refused export
- **WHEN** the user refuses the export dialog
- **THEN** askkey fails and does not create the file

### Requirement: The export file is created for its owner
askkey SHALL create FILE with mode 0600 and MUST NOT overwrite an existing file. askkey SHALL check FILE before it asks for a passphrase, and SHALL use exclusive creation as the final check when a file appears later. askkey MUST NOT change the access control entries that the folder passes to FILE. A volume without permissions, such as exFAT, ignores the mode. A failed export SHALL remove its incomplete FILE as a convenience; this is not a protection.

#### Scenario: Permissions
- **WHEN** askkey finishes `askkey export out.aea` on a volume with permissions
- **THEN** the mode of `out.aea` is 0600

### Requirement: The export file records dates
The export file SHALL carry each secret's name, value, creation date, and modification date. The report SHALL NOT claim that these dates are restored.

#### Scenario: Dates in the export
- **WHEN** `askkey export out.aea` finishes
- **THEN** the archive holds each name with its creation and modification dates

### Requirement: The import passphrase comes from a hidden prompt
`askkey import` SHALL read the passphrase from a hidden prompt once, MUST NOT accept it as an argument, from standard input, or an environment value, and MUST NOT pass it to another process. A passphrase longer than 256 bytes or one that is not UTF-8 SHALL be refused with status 64, and askkey SHALL append `.askkey-backup` to a passphrase of fewer than 20 bytes before it opens the file, as export does. Without a terminal, `askkey import` SHALL fail before any prompt, and a passphrase that does not open the file SHALL store nothing.

#### Scenario: Wrong passphrase
- **WHEN** the user types a passphrase that does not open the file
- **THEN** askkey fails with status 65 and stores nothing

#### Scenario: Right passphrase
- **WHEN** the user types the export passphrase
- **THEN** askkey continues to the restore step

#### Scenario: Not a terminal for the import prompt
- **WHEN** a script pipes input into `askkey import out.aea` without a terminal
- **THEN** askkey fails with status 69 before any prompt

#### Scenario: Limit-length passphrase
- **WHEN** the typed passphrase fills the terminal line limit
- **THEN** askkey fails with status 64 before it opens the file

#### Scenario: Too long
- **WHEN** the typed passphrase is 257 bytes long
- **THEN** askkey fails with status 64 before it opens the file

### Requirement: Import restores with fresh protection
`askkey import` SHALL create each secret with the same protection that `askkey set` uses on the machine it runs on. The import MUST NOT need one dialog per secret: after its one approval, askkey SHALL store every record with no further dialogs. askkey SHALL keep each name's index entry and value item consistent: a name removed or newly added while the approval is open leaves no unlisted value, and such records SHALL be reported for a re-run.

#### Scenario: Restore on a new Mac
- **WHEN** the user runs `askkey import out.aea` on a Mac that has none of the exported names and approves the restore dialog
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
`askkey import` SHALL print, when it finishes, the restored count and each name that a failed write left unrestored, with the reason. askkey SHALL exit 0 when the approval was granted and the run completed, 77 when the approval was refused, 65 when it could not open the file, and 64 when validation failed.

#### Scenario: Report
- **WHEN** the import restores one name and one write fails for another name
- **THEN** the report gives the restored count, the failed name, and the reason

#### Scenario: Exit statuses
- **WHEN** the user refuses the restore dialog
- **THEN** askkey exits 77 and stores nothing

### Requirement: Import tolerates an interrupted run
If `askkey import` stops after it stored some secrets, the stored secrets SHALL remain, and a re-run SHALL restore the rest. The re-run SHALL name the names that are now present among the replaced names in its one approval and restore them in place.

#### Scenario: Re-run after interruption
- **WHEN** an import stopped after two secrets were stored and the user runs the same command again
- **THEN** the remaining names are restored and the two stored names follow the replace path

### Requirement: Help text warns about password resets
The help for `export` and `import` SHALL say that a password reset done outside System Settings empties the data protection keychain, that every app's items in it are lost, and that the export file is then the only copy of the secrets. The README SHALL carry the same warning with a recovery guide that says which failures Time Machine covers and which only the export file covers, and that gives the steps to decrypt the exported file with `aea decrypt` on a Mac without askkey.

#### Scenario: Export help
- **WHEN** the user runs `askkey export --help`
- **THEN** the output carries the password-reset warning

#### Scenario: Recovery guide
- **WHEN** the user reads the README
- **THEN** it says which failures a Time Machine restore covers and which only the export file covers, and shows the `aea decrypt` steps

### Requirement: Export writes one encrypted archive
`askkey export FILE` SHALL write every secret into one passphrase-encrypted Apple Encrypted Archive (AEA) that uses the password profile, one payload holding a format version and every name, value, creation date, and modification date. Dates SHALL use ISO 8601 with fractional seconds.

#### Scenario: Successful export
- **WHEN** the user runs `askkey export secrets.aea` with two secrets stored
- **THEN** askkey writes the file and prints that it exported two names

#### Scenario: Recoverable without askkey
- **WHEN** a Mac without askkey runs `aea decrypt` on the exported file with the export passphrase
- **THEN** the payload is written and can be read

#### Scenario: Date without fractional seconds
- **WHEN** a payload holds the date `2026-12-11T10:00:00Z`
- **THEN** askkey fails with status 64 and stores nothing

### Requirement: Export names the file and refuses to overwrite
FILE without an extension SHALL get .aea added, and the written name SHALL appear equally in the dialog, the already-exists error, and the report. askkey SHALL write nothing when askkey lists no secrets or when the written name already exists.

#### Scenario: Name without .aea
- **WHEN** the user runs `askkey export secrets`
- **THEN** askkey writes `secrets.aea` and prints that name in the report

#### Scenario: File already exists
- **WHEN** the user runs `askkey export existing.aea` and `existing.aea` exists
- **THEN** askkey fails with status 64 and does not change that file

#### Scenario: No secrets
- **WHEN** askkey lists no secrets and the user runs `askkey export out.aea`
- **THEN** askkey fails with status 64 and does not create `out.aea`

### Requirement: A failed export leaves no file
askkey SHALL hold the file content in memory until every input is collected and approved, and SHALL then write it to FILE. If a write fails, askkey SHALL remove FILE. A killed process can leave an incomplete FILE that holds only encrypted data.

#### Scenario: Failed write
- **WHEN** a write fails during `askkey export out.aea`
- **THEN** askkey fails and removes the incomplete `out.aea`

#### Scenario: Existing file
- **WHEN** a file appears at FILE before askkey creates it
- **THEN** askkey fails and does not change that file

### Requirement: Import validates the archive before it stores
`askkey import FILE` SHALL open FILE as an AEA archive with the passphrase, SHALL validate the format version, every name against the name rules, and every value against the single-line text rule before it stores anything, and SHALL store nothing when the file structure or any record is not valid. askkey SHALL fail with status 64 when the payload is unreadable or of an unknown version.

#### Scenario: Payload that is not an askkey payload
- **WHEN** the user runs `askkey import wrapper.aea` on an archive that opens but holds other content
- **THEN** askkey fails with status 64 and stores nothing

#### Scenario: Bad record
- **WHEN** the file holds a name that breaks the name rules
- **THEN** askkey fails with status 64 and stores nothing, even when other records are valid

### Requirement: Import refuses a file that does not open
`askkey import` SHALL fail with status 65 and store nothing when FILE is missing, is not an AEA archive, or is damaged.

#### Scenario: Not an archive
- **WHEN** the user runs `askkey import other.aea` on a file that is not an AEA archive, such as a `.dmg` file from an earlier build
- **THEN** askkey fails with status 65 and stores nothing

#### Scenario: Damaged archive
- **WHEN** the user runs `askkey import damaged.aea` on an AEA archive with changed bytes
- **THEN** askkey fails with status 65 and stores nothing

#### Scenario: Missing file
- **WHEN** the user runs `askkey import absent.aea` and the file does not exist
- **THEN** askkey fails with status 65 and stores nothing

### Requirement: Import accepts only askkey's archive profile
`askkey import` SHALL accept only an AEA archive that uses the password profile, and SHALL refuse any other AEA profile with status 65 and store nothing. A payload file that holds the same name twice SHALL be invalid with status 64.

#### Scenario: Other AEA profile
- **WHEN** the user runs `askkey import other.aea` on an AEA archive made with a symmetric key
- **THEN** askkey fails with status 65 and stores nothing

#### Scenario: A name twice
- **WHEN** the payload holds the same name in two records
- **THEN** askkey fails with status 64 and stores nothing
