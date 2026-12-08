# Proposal

## Why

After `security` is set to "Always Allow" for a keychain item, any process that runs as the user can read that item without a prompt. Users need a command-line secret store where macOS releases a stored secret only after the user approves.

The protection applies to the stored value. After a release, the caller or child program holds the value, and other processes of the same user can possibly read it.

## What Changes

- Add `askkey`, a signed command-line tool that stores secrets in the macOS data-protection keychain, where macOS enforces user presence for each item.
- Add the commands `add`, `get`, `exec`, `list`, and `rm`.
- Offer three protection policies for each secret:
  - default: Touch ID or login password
  - `--watch`: also Apple Watch, which does not show what is approved
  - `--biometry-only`: the fingerprints enrolled when the secret was added
- Show one approval dialog for each invocation. The dialog names every secret and the operation.
- Add `askkey --skill`, which prints usage guidance for AI agents.
- Package the tool as `askkey.app` with the bundle identifier `com.natesilva.askkey`. Require macOS 15 or later.

Out of scope, for later changes:

- A graphical management UI.
- Public release work: notarization, Homebrew distribution, user documentation, and a second security review of `exec`, dialog construction, and approval before the first release.
- Remote approval, and approval from an iPhone.
- Protection for existing login keychain items. Users move those secrets into `askkey`.

## Capabilities

### New Capabilities

- `secret-storage`: how secrets are stored, protected, named, listed, replaced, and deleted.
- `secret-access`: how a secret is released to a caller, including approval, dialog text, `get`, `exec`, and failure behavior.
- `agent-guidance`: the guidance that the tool gives to AI agents.

### Modified Capabilities

None.

## Impact

- New Swift codebase. The repository has no source code now.
- New dependency: `swift-argument-parser`.
- Requires Xcode, an Apple Developer account, signing certificates, and provisioning profiles for the release, development, and prototype identifiers.
- Background: `docs/kctouch-review-notes.md` describes the failures that this design must prevent. `docs/plan-review.md` is an adversarial review of an earlier version of this plan.
