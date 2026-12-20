# Security checklist

`scripts/check-security.sh` does the automated checks. `mise run release` runs it before notarization, and a failed check stops the release. A person does the manual checks, because askkey releases a secret only after a person approves.

## Automated checks

To run these checks without a release, use `mise run build:release` and then `mise run check:security`. The script shows no approval dialog.

| Check | Expected |
|---|---|
| Signature of every program in the app, also of the Sparkle programs | Developer ID of the askkey team, hardened runtime, secure timestamp |
| Entitlements | the app has only its identifier, its team, and the release access group; the Sparkle programs have none |
| Update settings in `Info.plist` | the feed and the updates must be signed, an invalid signature is never accepted, and package updates are off |
| Sparkle code in the command line tool | Sparkle is linked with delayed initialization, and `askkey` does not initialize it |
| [Published advisories](https://github.com/sparkle-project/Sparkle/security/advisories) for Sparkle | none affects the version in the app, except the [reviewed advisories](#reviewed-sparkle-advisories) |
| Cache, session, defaults, and logging calls in `Sources` | none, and an approval with Touch ID cannot be used again |
| Library injection with `DYLD_INSERT_LIBRARIES` | the library does not load into `askkey`, but loads into a control program |
| `askkey run --env DYLD_INSERT_LIBRARIES` | status 64 |
| Silent read with the `security` tool | status 44. The release build must have at least one secret |
| Forged items in the login keychain, for the secrets and for the index | `askkey list` does not show them, and `askkey get` gives status 66. The script deletes the items afterwards |
| Other apps in `~/Applications`, `/Applications`, and `build/` that claim the release access group | none. Other places are not searched |

## Manual checks for every release

Do these checks on the installed release build (`mise run install:release`).

| Check | Expected |
|---|---|
| Run `askkey get NAME` and approve with Touch ID | one dialog, then the value |
| Run `askkey get NAME` again and cancel | a new dialog, then status 77 and no value |
| Search for `com.natesilva.askkey` in Keychain Access | only index items are visible; no protected value is shown |

## Manual checks after a change

Do these checks if the approval code, the storage code, or the minimum macOS version changed. Write the new date in the table.

| Check | Expected | Last pass |
|---|---|---|
| Approve with a typed password, and then with Apple Watch | the value is released | 2026-12-08 |
| Do not answer the dialog for 60 seconds | status 75 | 2026-12-08 |
| `askkey run --env NAME -- /bin/sh -c 'exit 7' 'x   y'` | the dialog ends in `"exit 7" "x \x20\x20y"`, and the status is 7 | 2026-12-08 |
| macOS 15.6.1 with no fingerprint | a secret is stored, and is released with the password | 2026-12-08 |
| macOS 15.6.1 over SSH with no one logged in | status 69, and nothing is released or stored | 2026-12-08 |

## Reviewed Sparkle advisories

The script stops at an advisory that affects the version of Sparkle in the app, or whose version range it cannot read. After a review, add the advisory to `reviewed_advisories` in `scripts/check-security.sh` and record the reason here.

| Advisory | Reason |
|---|---|
| [GHSA-gcjm-h3jh-p2vc](https://github.com/sparkle-project/Sparkle/security/advisories/GHSA-gcjm-h3jh-p2vc) | It concerns package updates, which `SUAllowsPackageUpdates` = false turns off. |

## Accepted risks

These are decisions about findings in `plan-review.md`, not checks. Review them if the design changes.

| Finding | Decision |
|---|---|
| A value given through `run` is readable by processes of the same user | accepted limit, stated in `askkey run --help` and in the skill |
| The caller controls what the program does that `run` starts | accepted limit, stated in the skill |
| `.userPresence` accepts Apple Watch, which shows no details | accepted risk, recorded in `platform-findings.md` |
