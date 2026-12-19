# Security checklist

Run on the release build (`~/Applications/askkey.app`) on 2026-12-08, macOS 27.2.1. Run it again before each release.

## Quick tests from `kctouch-review-notes.md`

| # | Check | How | Expected | Result |
|---|---|---|---|---|
| 1 | Signature | `codesign -dv --verbose=4 $(which askkey)` | Developer ID, Team ID, `runtime` flag, secure timestamp | pass |
| 1a | Entitlements | `codesign -d --entitlements - --xml ~/Applications/askkey.app` | release access group only; no `get-task-allow`, `allow-dyld-environment-variables`, or `disable-library-validation` | pass |
| 2 | Keychain and ACL | Keychain Access | only index items are visible; no protected value is shown | verified with the prototype only (see `platform-findings.md`); not rerun on the release build |
| 3 | Silent read | `security find-generic-password -s com.natesilva.askkey -a NAME -w` | status 44, no value | pass |
| 4 | Forged cache or index | add login keychain items for `com.natesilva.askkey.index` and `askkey` with `security add-generic-password -A`, then `askkey get forged`; delete them afterwards | askkey ignores them (status 66) | pass |
| 4a | No cache or logging | search `Sources` for cache, session, defaults, and logging calls | none | pass |
| 5 | Library injection | `DYLD_INSERT_LIBRARIES=test.dylib askkey list`, with a dylib that prints from a constructor | the library does not load | pass |

## Updater

Run on a release build on 2026-12-18. The build was not notarized.

| # | Check | How | Expected | Result |
|---|---|---|---|---|
| 1 | Signatures of the Sparkle programs | `codesign -dv --verbose=4` on `Sparkle.framework`, and on `Autoupdate` and `Updater.app` in its `Versions/B` folder | Developer ID, Team ID, `runtime` flag, secure timestamp | pass |
| 2 | Entitlements of the Sparkle programs | `codesign -d --entitlements -` on the same three items | no entitlements | pass |
| 3 | No Sparkle code in the command line tool | `otool -l askkey.app/Contents/MacOS/askkey-app`, then the test in `platform-findings.md` | `delay-init` on the load command for Sparkle; Sparkle is never initialized for `askkey` | pass |
| 4 | Feed and update verification | `plutil -p askkey.app/Contents/Info.plist` | `SURequireSignedFeed` and `SUVerifyUpdateBeforeExtraction` are true, `SUSignedFeedFailureExpirationInterval` is 0, `SUAllowsPackageUpdates` is false | pass |
| 5 | Known defects of Sparkle | [published advisories](https://github.com/sparkle-project/Sparkle/security/advisories) | none affects the version in `Package.resolved` | pass (2.11.0) |

## High findings from `plan-review.md`

| # | Finding | Check | Result |
|---|---|---|---|
| 1 | `run --env` could set `DYLD_*` | `askkey run --env DYLD_INSERT_LIBRARIES -- /bin/ls` gives status 64 without a dialog | pass |
| 2 | A value given through `exec` is readable by processes of the same user | limit is stated in the README, and the skill does not call `exec` safe | accepted limit |
| 3 | The caller controls what the `exec` program does | limit is stated in the README; the design guarantee does not claim otherwise | accepted limit |
| 4 | `.userPresence` accepts Apple Watch | confirmed. Every secret uses it by decision; the README states that the watch shows no details | accepted risk |
| 5 | Prototype builds with access to release secrets | of the app bundles in `~/Applications`, `/Applications`, and `build/`, only `askkey.app` claims the release access group. Other places are not searched | pass |

## Approval behavior

| Check | Result |
|---|---|
| Two invocations show two dialogs | pass |
| `exec -- /bin/sh -c 'exit 7' 'x   y'`: the dialog ends in `"exit 7" "x \x20\x20y"` and the status is 7 | pass |
| Touch ID, typed password, Apple Watch | pass |
| No answer for 60 seconds gives status 75 | pass |
| Cancel gives status 77 | pass |
| macOS 15.6.1 with no fingerprint: a secret is stored and released with the password | pass |
| macOS 15.6.1 over SSH with no one logged in: status 69, nothing released or stored | pass |
