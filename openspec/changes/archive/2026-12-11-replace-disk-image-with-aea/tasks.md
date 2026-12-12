# Tasks

## 1. AEA module

- [x] 1.1 Add `EncryptedArchive` in `Sources/AskKeyCore/EncryptedArchive.swift` with `write(payload:passphrase:destination:)` and `withPayload(_:passphrase:_:)` on the password profile with compression `none`. Verify with a unit test that a payload written with a passphrase reads back equal.
- [x] 1.2 Measure the minimum and maximum password length that the framework accepts (measured: 20 to 256 bytes), append `.askkey-backup` to a passphrase under 20 bytes, and set the askkey maximum to 256 bytes. Verify with tests for lengths 8, 19, 20, 256, and 257, with a multi-byte passphrase, and with a test that `aea decrypt` opens a short passphrase only with the padding.
- [x] 1.3 Write the archive to a hidden `.askkey-export-<uuid>` file with `O_EXCL` and mode 0600, then publish it with `renamex_np(RENAME_EXCL)`, and remove the hidden file on every failure. Verify with tests for an existing destination (unchanged, status 64), a failed write (no hidden file, no destination), and the final mode 0600.
- [x] 1.4 Map failures to statuses: missing file, not AEA, other profile, wrong passphrase, and damaged bytes give 65; a payload that fails to decode gives 64. Verify with one test for each case, and with a test that the same-profile archive made with a symmetric key is refused with 65.

## 2. Wire export and import

- [x] 2.1 Replace `EncryptedImage` calls in `SecretBackup.swift` with `EncryptedArchive`, change the default extension to `.aea`, and delete `EncryptedImage.swift`. Verify that `swift build` passes and that no `hdiutil` or `chmod` reference remains (`grep -r hdiutil Sources` prints nothing).
- [x] 2.2 In `SecretInput`, refuse a passphrase that is not valid UTF-8 for export and import with status 64. Verify with tests for both commands.
- [x] 2.3 Add a compatibility test that exports a file and runs `/usr/bin/aea decrypt -password FILE` on it, with an ASCII and a non-ASCII passphrase, and compares the output with the payload. Verify that the test passes on this Mac, and that the tests do not apply any normalization to the passphrase.
- [x] 2.4 Update `BackupTests.swift`: remove the hdiutil, mount, staging, sweep, and symlink tests, and keep the payload, restore, report, and approval tests. Verify with `swift test` that the whole suite passes.

- [x] 2.5 Test on macOS 15 in a VMPal VM: restore a snapshot, copy the built `askkey` and a file that the build exported, run `/usr/bin/aea decrypt` with the passphrase, and import the file with `askkey import`. Verify that the payload decrypts, that the import restores the secrets, and record the macOS version in the task notes. Revert the VM to its snapshot afterwards. Result: on macOS 15.6.1 (24G90), `aea decrypt` opened the export with `correct horse.askkey-backup` and refused `correct horse` with "Password is too short"; `askkey import` from the release build restored 2 of 2 secrets. The VM was reverted to the snapshot `2026-12-10 12:30 PM`.

## 3. Text and specs

- [x] 3.1 Update the help text of `ExportCommand.swift` and `ImportCommand.swift` (archive instead of disk image, `.aea` instead of `.dmg`). Verify with `askkey export --help` and `askkey import --help` that the password-reset warning is still present.
- [x] 3.2 Rewrite the README backup section: the `.aea` extension, the removal of the staging folder note, the `aea decrypt` recovery steps with the password-file warning, and the `.askkey-backup` padding rule for a passphrase under 20 bytes. Run the documented `aea decrypt` command on a real export and verify that it prints the payload.
- [x] 3.3 Update the Purpose line of `openspec/specs/secret-backup/spec.md`, which says "disk image". Verify with `grep -n "disk image" openspec/specs/secret-backup/spec.md`, which should print nothing after the archive step.
- [x] 3.4 Run an end-to-end check with the built app on this Mac: `askkey export out.aea` and `askkey import out.aea` on a Mac with two test secrets, and verify that both secrets return. Delete the test secrets and the file afterwards.

## Workflow follow-up

- Archive the change after the review requirements are satisfied, and verify that the archived `secret-backup` spec holds the new requirements.
