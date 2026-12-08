# Tasks

## 1. Prove the approach

- [x] 1.1 Show that an app opened by Finder has no arguments and `launchd` as parent, and that a run through a link from a shell or agent does not
- [x] 1.2 Show that the app, opened by Finder, reads the `PATH` of the login shell within the time limit, with zsh, bash, and fish where installed
- [x] 1.3 Show that a hardened, signed build can create and remove a link in a root-owned folder with an administrator prompt, and handles cancel

## 2. Release

- [x] 2.1 Build both architectures in `bundle.sh release`; verify with `lipo` and a run under Rosetta
- [x] 2.2 Store notarization credentials (the user runs `notarytool store-credentials`)
- [x] 2.3 Add `scripts/release.sh` and a `release` task; verify that a notarized, stapled zip is produced and that `spctl` accepts it
- [x] 2.4 Verify that a failed test or rejected submission leaves no zip

## 3. App window

- [x] 3.1 Add the link state and install logic; verify unit tests for the choice of folder, for missing, own, stale, and foreign files, and for the app location
- [x] 3.2 Add the window and the choice between window and command; verify unit tests for the choice
- [x] 3.3 Set the version to 0.2.0

## 4. Documents

- [x] 4.1 README: install by download, `ak`, the `PATH` line, and the release procedure

## 5. Verification

- [x] 5.1 In the macOS 15 VM, download the zip with the quarantine mark, open the app, install, and run `askkey` and `ak`, with `~/.local/bin` both on and off the `PATH`, including a canceled administrator prompt
- [x] 5.2 On the development Mac, replace the old release app with the new one, install the links, and verify that existing secrets and one approval still work
- [x] 5.3 Verify that a foreign `ak` is left unchanged and that the app refuses to install from another folder
