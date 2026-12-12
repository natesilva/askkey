# Proposal

## Why

The export file is an encrypted disk image that askkey creates and opens through the `hdiutil` child process. The image must be mounted to be read, so askkey needs about 320 lines in `EncryptedImage.swift` to handle plaintext on a mounted volume: an attach check, an encryption-flag check, a symlink check, strict detach, a staging folder, ACL clearing, and a stale-folder sweep. The backup tests are the largest test file of the app. Apple Encrypted Archive (AEA) with a password profile gives the same recovery property, because stock macOS opens it with `/usr/bin/aea`. It also needs no mount and no child process. A prototype round trip through the `AppleArchive` framework worked, and it rejected a wrong password, a damaged file, and a file that is not AEA.

## What Changes

- `askkey export` writes an AEA archive (password profile, scrypt key derivation, AES-CTR with HMAC) instead of an encrypted disk image. The payload is the same versioned JSON as before.
- `askkey import` reads only AEA archives.
- The default extension for a name without one changes from `.dmg` to `.aea`.
- askkey encrypts and decrypts in process through the `AppleArchive` framework. The `hdiutil` and `chmod` child processes, the mount, the staging folder, the stale-folder sweep, and the plist parsing are removed.
- The export file is written to a hidden file beside the destination with mode 0600, then renamed to the destination only when complete.
- Import checks that the file is an AEA archive with the password profile. Checks that only apply to mounted volumes (already attached, encrypted flag, symlink payload, detach) are removed.
- The README recovery steps change from "double-click the image" to "run `aea decrypt`".

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `secret-backup`: the container format, the default extension, the passphrase hand-off, the atomic write, the import validation, and the recovery instructions change. The approval dialogs, the restore behavior, the report, and the exit statuses do not change.

## Impact

- Code: `Sources/AskKeyCore/EncryptedImage.swift` is replaced by a smaller AEA module. `SecretBackup.swift`, `SecretInput.swift`, `ExportCommand.swift`, and `ImportCommand.swift` change their text and their call sites.
- Tests: `Tests/AskKeyCoreTests/BackupTests.swift` loses the hdiutil, staging, and mount tests and gains AEA tests.
- Docs: `README.md`, the command help text, and the `secret-backup` main spec.
- Dependencies: the system `AppleArchive` framework. Nothing else is added.
- Compatibility: askkey has never been distributed, so no reader for the old disk image format is kept and no migration is needed.
- Platform: AEA password archives need macOS 11.3 or later. `Package.swift` targets macOS 15, so no change is needed. The `aea` tool is present on macOS 15. Task 2.5 tests it on a macOS 15 VM in VMPal.
