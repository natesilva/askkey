# Proposal

## Why

A stored secret exists only inside the Mac's per-user data protection keychain, and its encryption keys live in the user keybag (`user.kb`). Measurements on macOS 15 and 27 (spike in this worktree, `tools/kcspike`) showed: a full-disk restore or a file-level restore of the keychain files recovers the secrets on the same Mac, a password change through System Settings keeps them, but a password change that bypasses Apple's own flow (`dscl`) destroys the keybag, macOS replaces the keychain with an empty one, and every secret is unrecoverable. A replacement Mac cannot decrypt the keychain at all, because `ThisDeviceOnly` items are bound to the device. No Apple mechanism, document, or dialog warns about any of this. Today a user with a dead Mac, a reset user account, or a new Mac has no path to their secrets other than entering them again at the source.

## What Changes

- New `askkey export FILE` command: writes every secret into one passphrase-encrypted disk image in the standard macOS format, so the file opens on any Mac with the passphrase alone, without askkey. The file is the only recovery path that survives a dead Mac, a replacement Mac, or a broken user account. One approval per export states the number of secrets and the file.
- New `askkey import FILE` command: restores secrets from that file. Each imported secret gets fresh macOS protection on the machine it lands on, because values never rely on the old Mac's keys. One approval covers the whole restore; it names the secrets that will be replaced, and every write then runs without a further dialog.
- Help text and README: a warning that a password reset done outside System Settings empties the data protection keychain (`user.kb-invalid`), so the export file is the only copy; a short recovery guide that states which failures Time Machine covers and which only the export file covers.
- No new window features, no cloud or sync features, and no keychain-file restore inside askkey: the spike showed keychain files only restore into the same account with the same password, so askkey documents that case instead of building for it.

## Capabilities

### New Capabilities

- `secret-backup` (as `specs/secret-backup/spec.md`): the `export` and `import` commands. Covers what the export dialog says and approves, the disk-image format and file-permission guarantees of the export file, what `import` validates and restores, the exit statuses, and the warning texts.

### Modified Capabilities

- `secret-storage` (as `specs/secret-storage/spec.md`): the requirement "Secrets are protected by macOS" states that programs outside askkey's access group MUST NOT be able to read a value and that secrets MUST NOT sync to other devices. The export feature needs one user-approved exception to both sentences, stated in the requirement, so validation keeps the rest of the guarantee intact.

## Impact

- `Sources/AskKeyCore`: a versioned JSON payload plus the writer that seals it into a passphrase-encrypted disk image with the stock macOS disk-image tool, reuse of `release`, `SecretInput`, and `Access` reasons for the new dialog texts.
- `Sources/askkey`: two new commands in the existing `ArgumentParser` tree, following the conventions of `set`, `get`, and `remove`.
- `Resources/en.lproj`: new dialog strings.
- `Resources/skills/askkey/SKILL.md` and `README.md`: the warning and the recovery guide.
- `Tests`: format, validation, and status tests for the new commands.
- Dependencies: Apple frameworks and stock macOS tools only; the image encryption is done by `hdiutil`, so askkey adds no crypto code and no new external dependency.
