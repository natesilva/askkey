Reviewed: kctouch (github.com/rgeraskin/kctouch) at commit `3cae942`, 2026-12-07.
Method: read all source plus the dependency source (go-keychain v0.0.1,
go-touchid `60941306d4c3`). Not built or run: the project needs cgo on macOS.

## Goal

Replace `security find-generic-password`. Once `security` is "Always Allow"ed
on an item, any process running as me can read that item silently. The
replacement must stop a **malicious process running as my user** from reading
secrets without a Touch ID prompt I really approved.

## Verdict on kctouch

Not suitable as is. It stops casual reads but not a hostile same-user process.

How it works: items are plain generic-password items in the login keychain. The
item's ACL trusts the kctouch binary. kctouch calls LocalAuthentication itself
before reading. **Touch ID is enforced in the tool, not by macOS.** Anything
that skips the tool's check, or runs code inside the tool, gets the secret.

## Shortcomings found

### 1. A forged auth cache skips Touch ID (critical)
- `auth()` always reads a keychain item `/kctouch/cache` (JSON `forTime` /
  `forAttempts`), even when no cache flags are passed.
- Nothing checks who wrote that item. Any process can create it:
  ```
  security add-generic-password -s /kctouch/cache -l /kctouch/cache -a x -A \
    -w '{"forAttempts":0,"forTime":"2999-01-01T00:00:00Z"}'
  ```
  After that, `kctouch get -s <anything>` returns the secret with no prompt.
- The README says "don't use the cache flags" if this matters. That does not
  help, because the cache is read in every case.

### 2. Code injection into the trusted binary (high, inferred, not tested)
- Release builds have only the ad-hoc linker signature: no Developer ID, no
  hardened runtime, no notarization.
- Without hardened runtime, `DYLD_INSERT_LIBRARIES=evil.dylib kctouch noop`
  most likely runs attacker code inside the binary that the keychain ACL
  trusts. That code can read items before any prompt.

### 3. Prompt does not say what is being read (medium)
- The prompt says only "get keychain entry". A malicious process can run
  `kctouch get -s <master-password>` when I expect a prompt, and I would
  approve it.

### 4. Auth cache is shared by all callers (medium)
- While a legitimate cache window is open, **any** process can read **any**
  item with no prompt. The cache is per account, not per caller or per item.

### 5. Empty fields act as wildcards (medium)
- go-keychain drops empty strings from queries, so an empty account matches
  every account.
- A cache opened with `-a work` also unlocks plain `get` (no `-a`).
- `rm -s X` with no `-a` can delete the service's items under every account.
  `rm` ignores `-l`.

### 6. Robustness and quality (low)
- go-touchid hangs forever if `canEvaluatePolicy` fails, because the semaphore
  is never signaled. It fails closed but can freeze scripts, for example over
  SSH.
- `UpdateItem(item, item)` uses the new label in its search, so
  `add -u -l NewLabel` probably fails with "not found" if the label changed.
- `-p <password>` on the command line shows in `ps` and shell history. This is
  documented.
- Tests cover only pure logic. Nothing tests the keychain or auth paths.
- One author, small project. The dependencies are an old keychain binding
  (v0.0.1) and an unversioned Touch ID wrapper.

### Not a problem
- The Touch ID or password dialog is a system dialog. A process cannot fake
  approval.
- Items are set to not sync to iCloud and to be accessible only when unlocked.
- Flags are checked before the prompt. Bad flags fail fast.

## Checklist for any other tool (or my own)

Ask each question. A "no" on a **must** item rules the tool out.

**Where Touch ID is enforced**
- [ ] **Must:** Is user presence enforced **by macOS**, not by the tool? The
      best case: data-protection keychain plus `SecAccessControl` with
      `.userPresence` or `.biometryCurrentSet`, which securityd enforces. The
      tool cannot skip it. This needs a properly signed binary with a
      `keychain-access-groups` entitlement.
- [ ] If enforcement is only in the tool, is that clearly documented? Then
      check every item below with extra care.

**Binary integrity**
- [ ] **Must:** Is it signed with **hardened runtime** (`codesign -dv` shows
      `flags=0x10000(runtime)`), so DYLD injection is blocked?
- [ ] Developer ID signed and notarized? Is the keychain ACL tied to the
      designated requirement, not a cdhash that changes on every upgrade?
- [ ] Is the install location writable by my user (for example
      `/opt/homebrew`)? Can another process replace the binary? Does the
      keychain ACL catch that?

**Bypass state**
- [ ] **Must:** Is there any "remember auth" or cache state that skips the
      prompt? If yes: where is it stored, can another same-user process create
      or change it, and is it read even when caching is "off"?
- [ ] Is a cache scoped to the calling process or one item, or does it unlock
      everything for everyone?
- [ ] Can caching be turned off completely, for example at build time?

**Prompt quality**
- [ ] Does the prompt name the item being read, and ideally the calling
      process?
- [ ] Does every read get its own prompt, or does one approval allow several
      reads?

**Query correctness**
- [ ] Do empty or omitted fields become wildcards that match other items on
      get or delete?
- [ ] Can it read or delete items that it did not create?

**Secret handling**
- [ ] Can I give the secret on stdin or a TTY prompt instead of argv?
- [ ] Is the secret output only to stdout, never logged in verbose or debug
      mode?

**Failure behavior**
- [ ] Does it fail closed (and not hang) when there is no UI, for example over
      SSH or with the lid closed?

**Quick tests to run on a candidate**
1. `codesign -dv --verbose=4 $(which <tool>)`: check for the hardened-runtime
   flag and a real Team ID.
2. Look in Keychain Access at the item the tool creates. Check the Access
   Control tab or the ACL and the keychain it is in (login or
   data-protection).
3. Try `security find-generic-password -s <svc> -w` on an item the tool
   created. It must not return the secret silently.
4. Search the source for any cache, "remember" or "session" item. Try to
   create it from outside with `security add-generic-password ... -A`.
5. Run `DYLD_INSERT_LIBRARIES=/path/test.dylib <tool> ...` with a dylib that
   logs from a constructor. It must not load.

## If I fork kctouch instead

1. Delete the `getCache` and `storeCache` calls in `auth()` (`cmd/root.go`),
   so every operation prompts.
2. After each build: `codesign -s - -o runtime -f kctouch`. Then add the items
   again, because the ACL trusts the exact binary hash.
3. Put the service, account and label in the prompt text.
4. Require `-a` (or handle empty fields on purpose) on `get` and `rm`.

Remaining risk: any process can still start a real prompt that I might
approve. Only macOS-enforced access control removes the tool from the trust
chain.
