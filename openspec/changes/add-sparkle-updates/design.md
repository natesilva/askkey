# Design

## Context

- One executable serves the window and the command line. `Entry.swift` selects the mode from the program name. A library that is linked in the normal way therefore loads in every command, also in commands that read secrets.
- There is no Xcode project. `scripts/bundle.sh` assembles the bundle, writes `Info.plist`, and signs one program. It has no step for frameworks or nested programs.
- `CFBundleVersion` is the commit count of `HEAD`. `release.sh` requires `HEAD` to be the tip of `origin/main`.
- The app quits when its last window closes, so checks happen only while the window is open. This limit is accepted.
- Command links and skill links lead to paths inside `/Applications/askkey.app` or `~/Applications/askkey.app`.
- boxcar already uses Sparkle with a feed on GitHub Pages and a cask in `natesilva/homebrew-tap`. Its release script is the model for this change.

## Goals / Non-Goals

**Goals:**
- Sparkle code runs only in the window process.
- A failure in the release process never leaves a feed that lists a missing or unsigned archive.
- The Homebrew change can add a cask without a change to the app bundle or the version format.

**Non-Goals:**
- Updates without an open window.
- A custom update user interface. Sparkle's standard dialogs are used.

## Decisions

### Delayed loading of Sparkle
`bundle.sh` links Sparkle with the linker's delayed initialization (`-delay_framework`), and only `Updater.swift` refers to Sparkle. The command line mode creates no `Updater`, so it runs no Sparkle code.

A test with a small C library on macOS 27 showed that the library's startup code does not run until the first call, also when the program starts through two links. The test did not cover Sparkle, Swift, or macOS 15. SwiftPM and the module map of Sparkle can also add a normal link to the framework, which would cancel the delay. Task group 1 therefore tests this before other work. If the test fails, stop and revise this design with the user.

Alternatives:
- Normal link: rejected, because third-party startup code would run in each process that reads a secret.
- Separate program for the window: rejected. The provisioning profile authorizes the main program of the bundle, so a second program that reads secrets would probably need its own nested app.
- A plug-in bundle that links Sparkle and is loaded at run time: the first alternative to examine if delayed loading fails. It needs another build product and another signature.

### Feed settings exist only in release builds
`bundle.sh release` writes the Sparkle settings into `Info.plist`. The app creates the updater and its controls only if `SUFeedURL` is present. The development build has no such entry, so it needs no separate flag in the code.

| Setting | Value | Reason |
|---|---|---|
| `SUFeedURL` | `https://natesilva.github.io/askkey/appcast.xml` | same method as boxcar |
| `SUPublicEDKey` | public key for askkey | verifies feed and archive |
| `SUEnableAutomaticChecks` | true | checks are on, with no question |
| `SUVerifyUpdateBeforeExtraction` | true | no unpacking of unverified data |
| `SURequireSignedFeed` | true | a person who controls the feed host cannot change its content |
| `SUSignedFeedFailureExpirationInterval` | 0 | by default, Sparkle accepts a feed without a valid signature 20 days after the first failure. The value 0 also turns off key rotation |
| `SUAllowsPackageUpdates` | false | askkey never ships an installer package |

Other settings keep their defaults: one check each day, no automatic installation, and no system profile.

The feed address and the public key come from `mise.toml` as `ASKKEY_FEED_URL` and `ASKKEY_UPDATE_PUBLIC_KEY`. A person who builds askkey for another team sets an empty feed address or their own values in `mise.local.toml`. Without this, their build would accept updates from the author's feed.

### A signing key for askkey only
The update signing key is separate from boxcar's key, so the exposure of one key does not affect the other app. It is stored in the login keychain under its own account name, with an offline backup. The key is not in the repository.

### Reduced and signed framework
`bundle.sh` copies `Sparkle.framework` into `Contents/Frameworks` and removes `XPCServices`, which only sandboxed apps need. It then signs from the inside to the outside: `Autoupdate`, `Updater.app`, the framework, and the app. Only the app signature gets the entitlements file. `--deep` is not used, because Sparkle's documentation advises against it. Both build variants embed the framework, because both use the same program.

### Release order
1. Preflight, in addition to the existing checks: clone the `gh-pages` branch, and compare the commit count with the build numbers in `appcast.xml`.
2. Test, build, notarize, staple, and create the zip, as now.
3. Run `scripts/publish-feed.sh --dry-run`. It clones the latest `gh-pages`, runs `generate_appcast` on a folder that contains the new zip and that feed, and checks that the new entry and the feed have a signature.
4. Create the GitHub release.
5. Run `scripts/publish-feed.sh`, which does the same work again and pushes the feed to `gh-pages`.

The feed is generated before the GitHub release, so a missing signing key stops the release while nothing is public. It is pushed after the release, so it never lists an archive that does not exist. Each run starts from the latest feed, so a change that another maintainer makes during the release stays in the feed. After a failure, the maintainer runs the same script again. The later Homebrew change adds the cask update after step 5.

The folder contains only one zip, so `generate_appcast` creates no delta updates. The zip is small, and several published Sparkle advisories concern delta updates.

`generate_appcast` comes from the Sparkle package that SwiftPM downloads to `.build/artifacts`, so its version always matches the framework.

### Homebrew
The cask will declare `auto_updates true`. Homebrew then reads the version from the installed app, upgrades an older app, and skips an app that is current. This comparison needs a plain version such as `0.4.0` in `CFBundleShortVersionString` and in the cask. Both updaters replace the app at the same path, so links continue to work.

The setup page knows only links in `~/.local/bin`. If the cask links the commands into Homebrew's folder, the setup page still offers an installation. The Homebrew change must handle this.

## Risks / Trade-offs

- [Delayed loading does not work with Sparkle or on macOS 15] -> Test it first, and stop if it fails.
- [A person who uses only the command line gets no updates through Sparkle] -> Accepted. The README states it.
- [Loss of the signing key: installed apps accept no further updates] -> Offline backup. `docs/RELEASING.md` describes it.
- [Exposure of the signing key: another person can sign an update] -> They also need write access to the feed. The key stays in the keychain of the release machine.
- [Sparkle has a security defect] -> Update Sparkle for each release. `docs/security-checklist.md` gets a check of the published advisories.
- [The commit count decreases after a change to the history of `main`] -> The preflight check stops the release.
- [An update replaces the app while a command waits for approval] -> Test it, and record the result in `docs/platform-findings.md`.
- [Sparkle and `brew upgrade` run at the same time] -> Not handled. Either one leaves a signed app, or the person installs again.

## Migration Plan

1. Archive `publish-github-release`.
2. Do the manual setup: signing key, backup, `gh-pages`, GitHub Pages.
3. Publish the first version with the updater. Users of 0.3.0 install it by hand.
4. The release after that is the first one that reaches users through Sparkle.

To withdraw a bad release, remove its entry from the feed, sign the feed again, and publish a fixed version with a higher build number. Sparkle does not install older versions.
