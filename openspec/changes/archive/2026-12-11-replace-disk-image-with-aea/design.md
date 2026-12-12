# Design

## Context

See proposal.md for the motivation. The current export path builds a staging folder, runs `hdiutil create`, and renames the image. The current import path runs `hdiutil attach`, reads `askkey-secrets.json` from the mounted volume, and detaches. `SecretExport.perform` and `SecretImport.perform` already take the passphrase and the payload reader as parameters, so the tests replace them without a real image.

A prototype at `AppleArchive` showed the following on this Mac (Darwin 27.2):
- `ArchiveEncryptionContext(profile: .hkdf_sha256_aesctr_hmac__scrypt__none, compressionAlgorithm: .none)` with `setPassword(_:)`, written through `ArchiveByteStream.encryptionStream`, produces a file that `/usr/bin/aea decrypt -password FILE` opens.
- `ArchiveByteStream.decryptionStream` reads the file back to the original bytes.
- A wrong password, a changed byte, and a file that is not AEA each fail. A wrong password fails with `invalidValue`, a changed byte with `ioError`, and a non-AEA file returns `nil` from `ArchiveEncryptionContext(from:)`.
- The file starts with the ASCII text `AEA1`. `file` reports it as `data`.
- The output is padded: a 51-byte payload gave a 19,456-byte file.

## Goals / Non-Goals

**Goals:**

- Remove every child process, the mount, and the staging folder from export and import.
- Keep the property that a Mac without askkey can decrypt the file with a stock tool.
- Keep the payload schema, the approval dialogs, the restore logic, the report, and the exit statuses.

**Non-Goals:**

- No reader for disk images that earlier builds wrote. askkey has never been distributed.
- No Unicode normalization of the passphrase.
- No change to the payload JSON or its version number.
- No use of the AEA symmetric, public-key, or signature profiles.
- No Keychain storage of the archive password (the `aea -keychain` option).

## Decisions

1. **Profile: password profile 5 (`hkdf_sha256_aesctr_hmac__scrypt__none`), compression `none`.** The profile is the only AEA profile that derives its encryption from a typed passphrase, and it is authenticated. Compression is off because the payload is small text, and the archive padding already hides the size. Checksum mode, padding, and block size keep the framework defaults, so `aea decrypt` and the framework agree.
   Alternatives: the symmetric profile (rejected: the user would store a random key file next to the archive, which replaces the passphrase model); age or OpenPGP (rejected: neither is installed on a stock Mac, so recovery would need a download); keeping the disk image and only deleting code (rejected: the mount and the plaintext volume remain).

2. **Encryption and decryption run in process through the `AppleArchive` Swift API.** One small type, `EncryptedArchive`, replaces `EncryptedImage`. It offers `write(payload:passphrase:destination:)` and `withPayload(_:passphrase:_:)`, the same two entry points as today, so `SecretBackup.swift` changes only its call sites. The passphrase never leaves the process, which removes the "pass it through a pipe" rule.
   Alternatives: shell out to `/usr/bin/aea` (rejected: it takes the password from a file or from an argument, and a child process would bring back a part of the complexity this change removes).

3. **The passphrase is a UTF-8 `String`, and askkey does not normalize it.** The API takes a `String`. `SecretInput` already holds the typed bytes as `Data`, and it now also refuses bytes that are not valid UTF-8 with status 64. This is one validity check. The text that reaches the archive has the same UTF-8 bytes that the user typed. askkey does not convert it to NFC or NFD, so no normalization code or rule is needed, and `aea` reads the same bytes from a password file. The same rule applied to the disk image, which took the raw bytes. The AEA framework enforces its own password range, which Apple does not document (the header `AEAContext.h` only says that an internal size range is enforced). Measured on macOS 27: 20 to 256 bytes. askkey keeps its 8-character minimum and sets its maximum to 256 bytes. `EncryptedArchive` appends the fixed text `.askkey-backup` (14 ASCII characters that a user can type) to a passphrase of fewer than 20 bytes, so every 8-character passphrase reaches 22 bytes or more. The padding is part of the format: the README tells the user to type it when they decrypt with `aea`. The padding adds no secret, so the strength of a short passphrase stays what it was.
   Alternatives: a longer minimum for askkey (rejected: the user chose to keep short passphrases); a key derivation step before the framework (rejected: `aea decrypt -password` could not open the file); lossy conversion with `String(decoding:)` (rejected: it could change the passphrase and make the archive impossible to open with `aea`); ASCII only (rejected: it refuses valid passphrases and needs its own rule, with no gain in correctness); normalizing to NFC (rejected: `aea` would then need the same normalization, and the user could not decrypt with the stock tool when they type another form).

4. **The destination appears only complete, through a hidden file and an exclusive rename.** askkey creates `.askkey-export-<uuid>` beside the destination with `O_EXCL` and mode 0600, writes the archive, closes it, and renames it onto the destination with `renamex_np(RENAME_EXCL)`, so an existing destination is never replaced. On any failure askkey removes the hidden file. The staging folder, the `chmod -N` call, and the stale-folder sweep are removed. They protected a plaintext payload, and now the file holds only encrypted bytes, so a hidden file left by `SIGKILL` leaks nothing. The mode 0600 stays so that other accounts cannot copy the file.
   Alternatives: write straight to the destination with `O_EXCL` (rejected: a reader could see a partial file); plain `rename` (rejected: it would replace a file that appeared after the existence check).

5. **Import reads the whole payload into memory and decodes it.** `withPayload` opens the file, builds the context with `ArchiveEncryptionContext(from:)`, checks that `profile` is the password profile, sets the password, opens the decryption stream, and reads to the end. `SecretExportPayload.decode` then validates it. All failures before the decode return status 65. A wrong password and a damaged file return different framework errors, but askkey gives one message ("the file does not open: wrong passphrase or damaged file"), because the framework gives no stable way to tell them apart.
   Alternatives: map each framework error to its own message (rejected: the error values are generic and could change between macOS releases).

6. **The default extension is `.aea`.** A name without an extension gets `.aea`. Import ignores the extension and decides by the file content.

7. **Documentation of recovery without askkey.** The README shows `aea decrypt -i FILE.aea -o secrets.json -password PASSWORD_FILE`, where PASSWORD_FILE holds the passphrase, and warns the user to delete it afterwards. This is less convenient than a double-click. The README does not suggest `-password-value`, because it places the passphrase in the process list and in shell history.

8. **Tests use the real framework.** Encryption and decryption are fast and in process, so the tests drop the hdiutil fakes and write real archives in a temporary folder. A test also runs `/usr/bin/aea decrypt` on an exported file to pin compatibility with the stock tool. The seams in `SecretExport.perform` and `SecretImport.perform` (passphrase, payload reader, image writer) stay for the logic tests.

## Risks / Trade-offs

- [AEA is an Apple format with no independent implementation] → Recovery needs a Mac that has `/usr/bin/aea`. It exists on the Mac used for the prototype, and the minimum macOS version of the tool is not verified. The previous format also needed a Mac. The README says so, and task 3.2 states the minimum version after a check.
- [A non-ASCII passphrase typed in another normalization form will not open the file] → The terminal and macOS keyboards normally produce one form, and the stock tool has the same property. The README tells the user to prefer a passphrase that they can type the same way each time. Task 2.3 tests a non-ASCII passphrase through `aea`.
- [Framework error values are generic] → Decision 5 gives one message for wrong passphrase and damage. Tests pin the status (65), not the framework error value.
- [The recovery steps need a password file] → The README warns the user to delete the file after use. This is the cost of removing the mounted-volume path.
- [The padding rule is easy to forget at recovery] → The README states it next to the `aea decrypt` command. A file that fails with `aea` while the passphrase is under 20 bytes needs the padding. A test pins that `aea` refuses the unpadded passphrase.
- [The framework range is undocumented and could change] → askkey fails with status 64 when the framework rejects a password, and tests on each macOS release show a change.
- [Archive padding makes small exports about 19 KB] → Accepted. The size is irrelevant for a recovery file.

## Migration Plan

The change replaces two commands' file format and adds no stored data. askkey has never been distributed, so no export file in the old format exists outside development, and there is no migration. Rollback is a revert of the change.
