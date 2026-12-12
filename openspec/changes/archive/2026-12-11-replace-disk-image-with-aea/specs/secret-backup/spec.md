# Spec Delta

## MODIFIED Requirements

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

### Requirement: Help text warns about password resets
The help for `export` and `import` SHALL say that a password reset done outside System Settings empties the data protection keychain, that every app's items in it are lost, and that the export file is then the only copy of the secrets. The README SHALL carry the same warning with a recovery guide that says which failures Time Machine covers and which only the export file covers, and that gives the steps to decrypt the exported file with `aea decrypt` on a Mac without askkey.

#### Scenario: Export help
- **WHEN** the user runs `askkey export --help`
- **THEN** the output carries the password-reset warning

#### Scenario: Recovery guide
- **WHEN** the user reads the README
- **THEN** it says which failures a Time Machine restore covers and which only the export file covers, and shows the `aea decrypt` steps

## ADDED Requirements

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

### Requirement: The export file appears only when complete
askkey SHALL hold the file content in memory until every input is collected and approved, SHALL write it to a hidden file beside the destination that only the user can read, and SHALL make the file visible at FILE only when the content is complete. If the write stops early, askkey SHALL remove the hidden file, and the user SHALL find either the complete file or no file. A hidden file that a killed process leaves holds only encrypted data.

#### Scenario: Interrupted write
- **WHEN** an export stops before the file is complete
- **THEN** the user finds no usable partial file at FILE

#### Scenario: Failed write
- **WHEN** the archive cannot be written, for example because the disk is full
- **THEN** askkey fails, removes its hidden file, and leaves no file at FILE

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

## REMOVED Requirements

### Requirement: Export writes one encrypted disk image
**Reason**: The disk image format is replaced by an AEA archive, and the scenarios and details of this requirement change with it.
**Migration**: None. askkey has not been distributed. Replaced by the requirement "Export writes one encrypted archive".

### Requirement: The export file is written all at once
**Reason**: The disk image format is replaced by an AEA archive, and the scenarios and details of this requirement change with it.
**Migration**: None. askkey has not been distributed. Replaced by the requirement "The export file appears only when complete".

### Requirement: Import validates before it stores
**Reason**: The disk image format is replaced by an AEA archive, and the scenarios and details of this requirement change with it.
**Migration**: None. askkey has not been distributed. Replaced by the requirement "Import validates the archive before it stores".

### Requirement: Import accepts only askkey's image
**Reason**: AEA archives are not mounted, so the checks for an attached image, an unencrypted image, a payload symbolic link, and a failed detach do not apply. The duplicate-name rule moves to the new requirement "Import accepts only askkey's archive profile".
**Migration**: None. askkey has not been distributed, so no export in the old format exists to migrate.
