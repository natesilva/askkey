# askkey security review

> Review of the implementation at commit `f58c810` by `anthropic/claude-fable-5.2` through Pi, 2026-12-08. The text below the table is the report as written.

| Finding | Disposition |
|---|---|
| M1, M2, M4, L1, L2, L3, L8 | addressed by the change `harden-after-security-review`. M2: decoy names are not addressed |
| M3 | did not reproduce: the base address of an empty `Data` is not nil. No change |
| L4, L5, L6 | not changed: minor |
| L7 | version number addressed; the rest not changed |


## Verdict

I found no way to release a stored value without an approval. Each read goes through `readProtected` with an evaluated `LAContext` (`DataProtectionKeychain.swift:81-95`), and macOS enforces the item's access control. The weaknesses are around the guarantee: `add` needs no approval, the dialog text can be padded, one probable crash after approval, and several document claims that are stale or not verified.

Basis: I read all the listed sources. I ran read-only `codesign -d`, `codesign --verify`, `otool`, and `strings` on `build/*.app`, and `ls` on `~/Applications`. My one scratch experiment (`exp/main.swift`) did not compile, so every dialog-text and crash statement below is inferred from the code and was not run.

## Medium

### M1. `add` needs no approval, so a process can occupy a name and fix its policy
- Where: `Sources/askkey/Add.swift:37-40`, `SecretStore.swift:19-37`, `AskKeyError.swift:26`.
- Scenario: malware runs `askkey add prod-db` with a junk value and the default policy before the user does. The user later gets status 73, and the message tells them to use `--replace`. `--replace` keeps the policy and rejects `--biometry-only` (`Add.swift:28`), so the user's value is stored with the default policy (password and Watch accepted). The attacker can also store its own value under a name that the user's scripts already use, so `exec` gives an attacker-chosen value to a program.
- Change: in the status 73 message, show the current policy and tell the user to run `rm` and then `add` if they did not create the name. Document that `add` needs no approval and that `list` shows the policy.
- Confidence: high. Inferred from code, not run.

### M2. The dialog text can hide the important name among attacker text
- Where: `Access.swift:25-33`, `59-73`; `SecretName.swift:2`.
- Scenario A: the attacker adds three 128-character decoy names (no approval, see M1) and names them before the target secret. The target is the last item in about 400 characters of text. Names contain no spaces, so the system decides where the lines break.
- Scenario B: an argument is free printable ASCII and keeps runs of spaces, for example 150 spaces followed by "Touch ID to continue the software update". The text can look like a second system sentence after the names.
- Scenario C: the path is shown as resolved, not normalized (`ExecRequest.swift:72-79`), so `/usr/bin/../../tmp/x/gh` or a relative `PATH` entry gives a long path that starts with a trusted prefix.
- Change: limit the count or total length of names in one dialog, collapse or escape repeated spaces, and standardize the path (remove `.` and `..`) before display and `execve`.
- Confidence: medium. Inferred. The layout in the system dialog was not observed.

### M3. An empty argument probably crashes askkey after the approval
- Where: `Sources/askkey/Exec.swift:43` (`baseAddress!`).
- Scenario: `askkey exec --env A=a -- prog ""`. The dialog text supports an empty argument (`Access.swift:71`, test in `AccessTests.swift:28`). For an empty `Data`, `withUnsafeBytes` can give a nil base address, and the force unwrap traps after the values are in memory and before `execve`. The result is fail-closed, but the user approved a release that did not happen, and the spec requires a message and a status.
- Change: build the C strings with `strdup` or `withCString`, without the force unwrap. Add a test with an empty argument.
- Confidence: medium. Inferred, not run.

### M4. Document claims that are stale, contradictory, or not verified
- `docs/platform-findings.md:62` says `.userPresence` "cannot be the default policy". Line 63 makes it the default. Lines 38-41 and 58 describe a `--watch` policy that no longer exists. Line 46 says typed password is not tested, and line 47 says it works.
- `docs/security-checklist.md:11`: check 2 is marked pass from the prototype, but the header says the checklist was run on the release build.
- `docs/security-checklist.md:25`: "only `askkey.app` bundles from the release task claim the release access group" has no check. All three profiles authorize `K3E5T8BDA7.*` (`platform-findings.md:19`). I verified only the entitlements of the two bundles in `build/` and `~/Applications`.
- `tasks.md` 4.4 claims a unit test that the child exit status is returned, and 3.3 claims tests for conflicting options. `Tests/` contains neither. No test covers `Add`, `Get`, `Exec.replaceProcess`, or `Remove`.
- `platform-findings.md:50` says a biometry-only item is "not found" for delete after an enrollment change. `deleteProtected` treats not found as success (`DataProtectionKeychain.swift:97-102`), so `rm` removes only the index. The spec scenario "the secret is deleted" (`secret-storage/spec.md:82-84`) is not true: the old item stays in the keychain, unreadable and unreachable. The same applies to `--replace`.
- `platform-findings.md:51`: Keychain Access shows the index under "iCloud". No document explains this against "MUST NOT sync". The code sets `ThisDeviceOnly` and no synchronizable attribute (verified by reading, `DataProtectionKeychain.swift:29`); the label was not investigated.
- `design.md:41`: "Only askkey's access group and Apple's own tools can change the index". A process that can drive Keychain Access (Automation or Accessibility permission) can delete index entries without approval. The effect is a secret that is not listed until `add` fails with 73.

## Low

### L1. One invalid index entry stops every command
- Where: `DataProtectionKeychain.swift:52-61`.
- Scenario: `index()` throws on any entry with an unknown policy string. Development items written before commit `e4482c1` with the policy `watch` now make `list`, `get`, and also `rm` fail for all names. The same will happen to release items if a later version adds or renames a policy and the user runs an older build.
- Change: skip or mark an invalid entry in `list`, and let `rm` delete it.
- Confidence: high. Verified in code and `git show e4482c1`.

### L2. Watch consequence that the documents do not state
- Where: `SecretStore.swift:56-76`, `README.md:57`.
- Scenario: `rm` and `add --replace` of a default secret can also be approved blind on the watch. A blind approval of `--replace` puts an attacker value under a trusted name. The README describes only blind release.
- Change: one sentence in the README.
- Confidence: medium. Inferred from the shared approval path.

### L3. A replaced app can do more than capture `add` input
- Where: `README.md:61`, `scripts/install.sh:14-21`, `AskKeyCommand.swift:10`.
- Scenario: a replacement in `~/.local/bin` can pass a `get` to the signed build at the moment that the user expects a dialog, and keep the output. It also controls the `--skill` and `--help` text that agents are told to follow.
- Change: state this in the README. Consider `/Applications` in the packaging change.
- Confidence: high. Inferred.

### L4. Timeout path can wait without limit
- Where: `Approver.swift:39-42`.
- Scenario: after `invalidate()`, the second `answered.wait()` has no time limit. If the reply block does not run, askkey hangs.
- Change: wait with a short limit, then exit with status 75.
- Confidence: low. Inferred.

### L5. Shortened argument text can end inside an escape or a quote
- Where: `Access.swift:43-53`.
- Scenario: `tail.prefix(kept)` can cut `\xe2` in the middle or remove the closing quote. The mark is still shown, so the effect is cosmetic.
- Change: shorten before escaping, or cut at an escape boundary.
- Confidence: medium. Inferred.

### L6. Input handling
- `SecretInput.swift:16`: a pipe value that ends with `\r\n` keeps the `\r`.
- `SecretInput.swift:39`, `Exec.swift:38-49`: only the prompt buffer is cleared. Copies in `Data` and the C strings are not. Low value, because the caller receives the value in any case.
- `Exec.swift:23`: the environment is rebuilt from a `String` dictionary, so values that are not valid UTF-8 are changed or lost.

### L7. Build and signing
- Verified: both bundles have `flags=0x10000(runtime)`, only the three expected entitlements, and no `get-task-allow`. The release bundle has a Developer ID authority and a secure timestamp. `build/` and `~/Applications` hold the same CDHash for each build.
- The release binary has unused `LC_RPATH` entries for `@loader_path` and the Xcode toolchain. No load command uses `@rpath` (verified with `otool`). Remove them to reduce risk in later changes.
- `Info.plist` has no version field, so a user cannot tell builds apart. This matters because a signed build cannot be revoked (`design.md:95`).
- `bundle.sh:12` compares only the two identifiers. It does not stop a development identity or profile in the `release` case. This is inside the accepted signing-identity limit.
- `mise.toml` pins no Swift toolchain.

### L8. Agent skill
- `Skill.swift:31`: "Do not run `askkey get` by itself" permits `askkey get x | program`, which puts the value in a pipe that the agent controls.
- The skill does not tell the agent to give an absolute program path, although `PATH` and the working directory select the program (`ExecRequest.swift:76-79`).

## Not checked

- Any behavior of the keychain, LocalAuthentication, the dialog, the watch, or SSH. All such statements come from the documents.
- Whether the 512-character limit counts the reason alone or the full title. The margin is 12 characters.
- M2, M3, L4, and L5 at run time.
- `profiles/`, the embedded profiles, and the certificates.
- Whether macOS writes a core file for the hardened build when the caller raises the core limit.
- `swift-argument-parser` source, the compiled icon assets, and `swift test`.
- Notarization and Gatekeeper behavior.
