# Tasks

## 1. Code

- [x] 1.1 State the existing policy and the `rm` remedy when a name exists; verify unit tests
- [x] 1.2 Escape repeated spaces and resolve program paths with `.` or `..`; verify unit tests
- [x] 1.3 List an unrecognized policy as `unknown`, refuse to read or replace it, allow deletion; verify unit tests
- [x] 1.4 Add `askkey --version` and put the same version in `Info.plist`; verify with a build
- [x] 1.5 Change the skill text for `get`; verify unit tests
- [x] 1.6 Add the missing unit test for `--replace` with `--biometry-only`

## 2. Documents

- [x] 2.1 README: `add` needs no approval, a blind watch approval also covers `rm` and `--replace`, a replaced app can intercept `get`, an automated Keychain Access can delete index entries, and read all names in a dialog
- [x] 2.2 Remove contradictions and `--watch` remains from `docs/platform-findings.md`; correct checks 2 and 5 in `docs/security-checklist.md`

## 3. Verification

- [x] 3.1 Reinstall the release build, check with one dialog that `exec` returns the program's exit status and that escaped spaces read correctly, and add the check to `docs/security-checklist.md`
