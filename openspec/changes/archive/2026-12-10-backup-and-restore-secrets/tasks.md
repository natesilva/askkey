# Tasks

## 1. Payload and disk image

- [x] 1.1 Add the versioned payload type in `AskKeyCore`: JSON with a format version and one record per secret (name, value, creation date, modification date). Verify with unit tests that one round trip preserves every record, that an unknown version fails as invalid, and that malformed JSON fails as invalid.
- [x] 1.2 Add the disk-image writer: create a 0700 staging folder next to the destination, write the payload file inside it, run `hdiutil create -volname askkey-export -fs APFS -encryption AES-256 -stdinpass` with the passphrase piped to the child's standard input, set the finished image to mode 600, rename it onto the destination, and remove the staging folder on every exit path, so a refused destination or an hdiutil failure leaves no file and no staging remnants. Verify the staging, refusal, and cleanup logic with unit tests and the hdiutil path in task 5.1.

## 2. Export command

- [x] 2.1 Extend `SecretInput` with a prompt mode that never reads standard input: hidden passphrase prompt, typed twice at export, rejects a mismatch, an empty passphrase, and fewer than 8 characters with status 64, and reports no terminal with status 69. The passphrase then goes to the disk-image writer through a pipe, never as an argument or environment value. Verify with unit tests for the policy branches and one manual run of the prompt.
- [x] 2.2 Add the `Access.export(names:file:)` reason in the existing style: operation, every secret name, and the sentence that the file will hold their values under the passphrase. Verify with `AccessTests` that the text follows the existing escape and fitting rules and that an overflow fails with status 64.
- [x] 2.3 Implement `askkey export FILE` in `Sources/askkey`: refuse an existing FILE with status 64, refuse an empty store with status 64, require the approval (refusal and time limit mapped through `Approver.failure`), write through the writer from 1.2, and print the report with dates. Verify with unit tests over a fake keychain and approver that cover the approved, refused, existing-file, and empty-store paths.
- [x] 2.4 Add the export dialog and help strings to `Resources/en.lproj`, with the help warning that a password reset outside System Settings empties the data protection keychain and that the export file is then the only copy. Verify that the dev build prints it: `askkey-dev export --help`.

## 3. Import command

- [x] 3.1 Implement the `askkey import FILE` reading stage: hidden passphrase prompt once, then `hdiutil attach -stdinpass -readonly`, mount point parsed from the attach output, and the volume detached on every exit path; an open or decrypt failure maps to status 65 (wrong passphrase, corrupt or non-image file), a missing, unreadable, or unknown-version payload maps to 64, and prompt refusal without a terminal maps to 69. Verify with unit tests for each failure path over an image produced by the writer from 1.2.
- [x] 3.2 Implement the restore stage: per name call `SecretStore.set`, catch refusals per name and continue, collect skips with reasons, and print the final report that names each restored and skipped secret with the dates from the file. Verify with unit tests over a fake store that cover the all-new path, the replace path, a refused replace that skips one name, and the re-run after a simulated interruption.
- [x] 3.3 Map the exit statuses: 0 when at least one name was restored or skipped by an answered dialog, 65 when the image does not open or decrypt, 64 when payload validation fails. Verify by asserting the exit codes in the same unit tests as 3.1 and 3.2.
- [x] 3.4 Add the import help strings and the same password-reset warning to `Resources/en.lproj`. Verify that the dev build prints it: `askkey-dev import --help`.

## 4. Documentation and wiring

- [x] 4.1 Wire `export` and `import` into the root command listing in the order the other storage commands use (`get`, `list`, `set`, `remove`). Verify `askkey-dev --help` lists both.
- [x] 4.2 Write the README recovery guide: the password-reset warning, the table of failures that a full-disk Time Machine restore covers (same Mac, same account, working keybag) and of failures that only the export file covers (dead storage, new Mac, broken keybag), the two commands with their passphrase steps, and the steps to open the exported image on a Mac without askkey (double-click, enter the passphrase, read `askkey-secrets.json`). Verify the two example command lines run as written against the dev build with a test secret.
- [x] 4.3 Verify the agent skill is unchanged and still matches the bundled copy: `askkey-dev --skill | cmp - Resources/skills/askkey/SKILL.md`.

## 5. Integration verification

- [x] 5.1 Build the dev bundle with `scripts/bundle.sh dev`, then run one full round trip with a test secret: `askkey-dev export secrets.dmg`, delete the secret, `askkey-dev import secrets.dmg`, then `askkey-dev get` the secret on the approved path. The dialogs need the user's Touch ID or password.
- [x] 5.2 Verify the file guarantees on the written file: `stat -f "%Sp %p" secrets.dmg` shows owner-only access, `file secrets.dmg` shows an encrypted disk image with no readable metadata, a second export to the same path exits 64, and an import with a wrong passphrase exits 65.

## 6. Batch approvals

A measured complaint from the first round trip: the dialogs did not scale. Export halted at the 500-character dialog limit once the name list grew, and import asked once per replaced secret. Both commands now approve one dialog per run.

- [x] 6.1 Change the export approval to a count-based reason (how many secrets and the file, no name list), and add an `Access.restore` reason that states the count, lists the names it will replace up to the dialog limit with an "And K more." marker, and ends with the lost-values sentence. A set of any size now exports. Verify with `AccessTests` and the localization tests.
- [x] 6.2 Add `SecretStore.restore`: one approval that names the replaced set, then every record written with the shared authenticated context, replaced names in place through `updateProtected`, new names through `addProtected`; a refusal stores nothing and maps to status 77, and a failed write skips only that record. Rewrite `SecretImport` to call it once and report from its results. Verify with `BackupTests` and `SecretStoreTests`.
- [x] 6.3 Update the README backup section and the `import` help text to this dialog flow, and verify with `scripts/bundle.sh dev` that the dev build prints the new help and passes its tests.

## 8. Fixes from the read-only review

A read-only review agent reported ten findings on the finished change. The accepted ones are fixed here; the remaining answers are recorded in the design decisions and in the report to the user. The batch dialogs from group 6 were verified interactively by the user after implementation; the mounting checks from 8.3 and 8.4 changed after that run, so re-run one short export-and-import round trip before archiving.

- [x] 8.1 Strip inherited access control entries from the staging folder and the finished image with `chmod -N`, keep the mode write and verification, refuse continuing when stripping fails, and test an inherited grant. Verified by unit suite.
- [x] 8.2 Sweep stale `.askkey-export-*` staging folders before each export, report a staging path that cannot be removed, and state the interrupted-run window in the README and the spec.
- [x] 8.3 Refuse an already-attached image at import, parse `hdiutil attach -plist` for the mount point and device, detach by device, and stop before storing when the detach fails.
- [x] 8.4 Require an encrypted image through the measured `image-encrypted` flag, require a regular non-symlink payload entry, and reject repeated payload names with status 64.
- [x] 8.5 Keep each name's index entry and value item consistent when names change while the approval is open, reserve the index again on removal, and report changed records for a re-run.
- [x] 8.6 Refuse a typed passphrase at the terminal input limit on both prompts.
- [x] 8.7 Test that one approval context serves every restore write, trim the dialog-name list and the report lookups to single passes, and update the README approval guidance.

## 7. Nits from the first test run

The test run found two file-handling defects: an exported image whose stored passphrase carried a piped newline, so Finder rejected the typed passphrase, and a file name that kept the extension the user had to add by hand.

- [x] 7.1 Append `.dmg` to the export destination when the typed FILE has no extension, and use the written name in the dialog, the already-exists refusal, and the report. Verify with `BackupTests` and the `export --help` text.
- [x] 7.2 Pipe the exact passphrase bytes to `hdiutil` on create and attach (remove the appended newline), and pin the behavior with a real-image test that shows a passphrase plus a newline does not open the image. Images exported by earlier builds must be re-exported.
