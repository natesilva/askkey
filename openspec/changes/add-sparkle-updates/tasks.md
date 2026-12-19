# Tasks

## 1. Test of delayed loading

- [x] 1.1 Add Sparkle 2.11 or later to `Package.swift`, and add `Sources/askkey/Updater.swift`, which owns Sparkle's standard updater controller and is the only file that imports Sparkle. Verify: `swift build` and `swift test` succeed.
- [x] 1.2 In `scripts/bundle.sh`, link Sparkle with delayed initialization and add the run path `@executable_path/../Frameworks`. Verify: `otool -l` shows one load command for Sparkle, with the delay attribute.
- [x] 1.3 On macOS 27, start an unsigned copy of the bundled program with `DYLD_PRINT_INITIALIZERS=1`, as `askkey list` through a link and as `askkey-app`. Verify: Sparkle's initializers do not run for `askkey list`, and Sparkle starts for `askkey-app`. Record the result in `docs/platform-findings.md`.
- [x] 1.4 Repeat 1.3 on the macOS 15 VM and record the result. If 1.3 or 1.4 fails, stop and revise `design.md` with the user before group 2.

## 2. Bundle and signature

- [x] 2.1 Copy `Sparkle.framework` into `Contents/Frameworks` with its links intact, remove `XPCServices`, and sign `Autoupdate`, `Updater.app`, the framework, and the app in this order. Verify: `codesign --verify --strict --deep` succeeds for both variants, and `codesign -d --entitlements -` shows no keychain access group for the Sparkle programs.
- [x] 2.2 Add `ASKKEY_FEED_URL` and `ASKKEY_UPDATE_PUBLIC_KEY` to `mise.toml`, and write the settings from `design.md` into `Info.plist` for the release variant only. Fail if a feed address is set without a public key. Verify: `plutil -p` shows the settings in `askkey.app` and none of them in `askkey-dev.app`.
- [x] 2.3 Document both settings in `docs/BUILDING.md`, and state that a build for another team must not use the author's feed. Verify: a release build with an empty `ASKKEY_FEED_URL` has no Sparkle settings.

## 3. Update controls in the window

- [x] 3.1 Create the updater in `AskKeyApp` only if `Info.plist` has a feed address, and add "Check for Updates…" after "About askkey" in the app menu. Disable it while a check cannot start. Verify: a unit test covers the decision with and without a feed address, and the menu command opens Sparkle's dialog in a release build.
- [x] 3.2 Add an "Updates" section to `SetupPage` with a switch for automatic checks, shown only if the updater exists. Verify: the switch keeps its state after a restart, and `askkey-dev.app` shows neither the section nor the menu command.
- [x] 3.3 State in `README.md` that the window checks for updates once a day by contacting GitHub, that no usage data is sent, how to turn the checks off, and that the command line tool never checks. Verify: each statement matches the `app-updates` spec and the request that a proxy records.

## 4. Manual setup by the maintainer

- [x] 4.1 Create the update signing key for askkey with `generate_keys`, under an account name other than boxcar's, and store an offline backup. Confirm the option for the account name with `generate_keys -h`. Verify: the public key in `mise.toml` equals the key that `generate_keys` prints for that account.
- [x] 4.2 Create the `gh-pages` branch with a feed that lists no version, and enable GitHub Pages for `natesilva/askkey`. Verify: `curl -fsS https://natesilva.github.io/askkey/appcast.xml` returns the feed.

## 5. Release command

- [x] 5.1 Add the preflight to `scripts/release.sh`: clone `gh-pages`, and compare the commit count with the highest build number in the feed. Verify: a local feed with a higher number stops the script before `swift test`, and an empty feed passes.
- [x] 5.2 After the zip exists, generate the signed feed with `generate_appcast` from `.build/artifacts`, with the address of the GitHub release as the download prefix. Check the version, the build number, and the signature of the new entry. Verify: with the signing key unavailable, the script fails and creates no tag and no release.
- [x] 5.3 After `gh release create`, commit and push the feed to `gh-pages`. If the push fails, print the recovery command. Verify: a push to an invalid remote gives a non-zero status and the recovery text.
- [ ] 5.4 Update `docs/RELEASING.md` with the signing key, its backup, the feed, the new checks, the recovery from a failed feed push, and the withdrawal of a release. Verify: each command in the document runs as written.

## 6. Integration checks

- [x] 6.1 In a VM, install a release build with a test feed address, publish a second signed build with a higher number to that feed, and update. Verify: the app restarts as the new version, a secret stored before can be read after approval, and the links for `askkey`, `ak`, and the agent skill work.
- [x] 6.2 With the same setup, change one byte of the archive, then remove the signature of the feed, then list an older build. Verify: askkey installs nothing in each case.
- [x] 6.3 Install an update while `askkey get` waits for approval. Verify: the command completes after approval or fails with an error, and releases nothing without approval. Record the result in `docs/platform-findings.md`.
- [x] 6.4 In the VM, install the older build from a local cask with `auto_updates true`, let Sparkle update it, and run `brew upgrade`. Then repeat without the Sparkle update. Verify: Homebrew skips the updated app and upgrades the older app, and the command links work in both cases.
- [ ] 6.5 Add to `docs/security-checklist.md`: signatures and entitlements of the Sparkle programs, no Sparkle code in the command line tool, and a check of Sparkle's published security advisories. Run the full checklist on the release build. Verify: each entry has a result.

## Workflow follow-up

- Archive `publish-github-release` before this change, because both add requirements to `app-distribution`.
- Publish the first release with the updater, then confirm that the published feed lists it.
- Start the Homebrew change: the cask, its update in `release.sh`, and the detection of Homebrew links on the setup page.
