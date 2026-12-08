# Tasks

## 1. Prove the platform behavior (stop and revise the design if a check fails)

All prototypes use the `.spike` identifier and access group, except the second program in 1.3. Several checks need a person at the Mac.

- [x] 1.1 Create the App IDs and provisioning profiles for the release, development, and prototype identifiers (user action in the developer portal); verify with `security cms -D -i <profile>` and record whether the access group value is a wildcard
- [x] 1.2 Build a minimal Developer ID signed app bundle that adds and reads a protected item; verify it works through a symlink, and that `DYLD_INSERT_LIBRARIES` does not load a test library into it
- [x] 1.3 Verify that a second signed program with the development access group cannot find the item, and that an attribute query returns no value data
- [x] 1.4 Verify that index items without access control can be queried without a dialog, and that approval of a newly built access control reads a stored item
- [x] 1.5 Verify each policy's flags: approval by typed password, Apple Watch offered for the watch flags only, and biometry-only offers neither
- [x] 1.6 Verify that one `evaluateAccessControl` reads two items with one dialog, for each pair of policies
- [x] 1.7 Verify delete and update for each policy with and without an evaluated context, and read and delete of a biometry-only item after a fingerprint enrollment change
- [x] 1.8 Verify that invalidation removes an unanswered dialog, and record the result for SSH with a console session
- [x] 1.9 Record in `docs/platform-findings.md` all results above, the dialog text length limit, and Keychain Access behavior, and list the checks that were not done

## 2. Project and build

- [x] 2.1 Create the Swift package with library, executable, and test targets, minimum macOS 15, `mise.toml`, and `.gitignore`; verify `swift build` and `swift test` pass
- [x] 2.2 Add `mise` tasks that assemble, sign, and install a development build from configurable team, identifier, and profile, and that fail if it names the release access group; verify `codesign -dv --entitlements -` shows the hardened runtime and no `get-task-allow`, and verify the failure case
- [x] 2.3 Document build settings and installation in `README.md`; verify the documented commands run as written
- [x] 2.4 Add an app icon to the bundle; verify it appears in the Mac dialog and on Apple Watch

## 3. Secret storage

- [x] 3.1 Implement name validation; verify unit tests cover empty, leading `-`, quotes, newlines, non-ASCII, and length
- [x] 3.2 Implement the keychain store with index items and the three policies behind a protocol, with access control as a required input; verify unit tests cover write order, interrupted operations, and that a failed access control creation stores nothing, and that add and list work on the development build
- [x] 3.3 Implement `add` and `list`, with hidden input, pipe input, policy options, and help text about names and unreadable secrets; verify unit tests for input handling, conflicting options, and duplicate names

## 4. Approval and release

- [x] 4.1 Implement dialog text construction within the measured limit; verify unit tests cover field order, several secrets, non-ASCII escaping, argument shortening, and names that do not fit
- [x] 4.2 Implement approval with the strictest access control, the 60 second limit, and all exit statuses; verify unit tests for error mapping and a manual check of refusal and time limit
- [x] 4.3 Implement `get`; verify the output bytes equal the input bytes
- [x] 4.4 Implement `exec`; verify unit tests for program resolution, `VAR` rules including `DYLD_`, removal of inherited `DYLD_*`, all names checked first, and that the child exit status is returned
- [x] 4.5 Implement `rm` and `add --replace` with approval; verify unit tests show that refusal changes nothing, replace keeps the policy, and policy options are rejected
- [x] 4.6 Document the commands, policies, and every limit in the design's non-goals in `README.md`; verify each example runs as written

## 5. Agent guidance

- [x] 5.1 Implement `--skill` and the help text pointer; verify a test checks the frontmatter, each required instruction, and that no store access occurs

## 6. Release build and integration checks

- [x] 6.1 Add the release `mise` task (only after group 4 is complete); verify the hardened runtime, the release access group, and no `get-task-allow`, `allow-dyld-environment-variables`, or `disable-library-validation` entitlement
- [x] 6.2 Write `docs/security-checklist.md` from the quick tests in the review notes and the high findings in the plan review, run it on the release build, and verify that every item passes
- [x] 6.3 Verify every spec scenario that needs a person: two invocations, no answer, password fallback, watch approval of a default secret, no watch for biometry-only, biometry-only with the lid closed, and deletion after an enrollment change; in the macOS 15 VM, verify that the policies work and record SSH behavior with no one logged in
