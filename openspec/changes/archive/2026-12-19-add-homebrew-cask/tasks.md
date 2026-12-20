# Tasks

## 1. Homebrew tap cask

- [x] 1.1 Add `Casks/askkey.rb` to `natesilva/homebrew-tap` with the current version and SHA-256, the GitHub release zip URL, Sparkle appcast livecheck, `auto_updates true`, macOS 15 requirement, the app artifact, and both `binary` stanzas. Verify `brew audit --cask --online natesilva/tap/askkey` reports no problems and `brew info --cask natesilva/tap/askkey` lists the app and both commands.
- [x] 1.2 Add the askkey row and install command to the `natesilva/homebrew-tap` README. Verify the documented command uses the cask token `natesilva/tap/askkey`.

## 2. Command link detection and Setup page

- [x] 2.1 Change `CommandLineTool` and the link state check to inspect `HOMEBREW_PREFIX/bin` when set, `/opt/homebrew/bin`, `/usr/local/bin`, and `~/.local/bin`, and compare resolved link targets with the app's command line program. Count each command separately across folders, repair stale links in `~/.local/bin` even when Homebrew provides the command, and write a missing link only in `~/.local/bin` for a command without a working link anywhere. Add tests that cover a Homebrew link, a Homebrew link to another program, a stale local link next to a Homebrew link, a missing command installed in `~/.local/bin`, and a foreign file kept there. Verify with `swift test --filter CommandLineToolTests` and keep the existing agent skill link tests passing.
- [x] 2.2 Update the Setup page and `Resources/en.lproj/Localizable.strings` to show the Homebrew folder when a command is installed there, hide the install button for commands with a working link and no stale local link, refresh the page after installation, and keep the `~/.local/bin` `PATH` note only for links in that folder. Verify `swift test --filter LocalizationTests` passes and the app builds with `mise run build:dev`.

## 3. Cask publication and release automation

- [x] 3.1 Add `scripts/publish-cask.sh` with `--dry-run`. It must read the version and SHA-256 from the release zip, update the `version` and `sha256` lines in `Casks/askkey.rb` in a clone of `natesilva/homebrew-tap`, commit locally, push (or run a push dry run) unless it is a dry run, and exit successfully when the cask already has the same version and SHA-256. It must fail when the cask is missing or the cask version already equals the release with a different SHA-256. Verify with `zsh -n scripts/publish-cask.sh`, a dry run against the tap, and a second run that reports no change.
- [x] 3.2 Update `scripts/release.sh` to run `scripts/publish-cask.sh --dry-run` after notarization and before `gh release create`, and run the script for real after `publish-feed.sh`. On failure after the release exists, the command must print `mise exec -- scripts/publish-cask.sh dist/askkey-<version>.zip`. Verify with `zsh -n scripts/release.sh` and a failed cask dry run stops before any tag or GitHub release.
- [x] 3.3 Update `README.md` with the Homebrew install command and update behavior, and `docs/RELEASING.md` with tap push access, the cask update steps, verification commands, and recovery command. Verify the commands match the cask token, script name, and recovery output.

## 4. Integration verification

- [x] 4.1 Run `mise run test` and verify all tests pass.
- [x] 4.2 Install `natesilva/tap/askkey` with Homebrew and verify `askkey --version` and `ak --help` run the command line tool, the Setup page names the Homebrew folder and shows no install button, and `brew uninstall --cask askkey` removes the app and both Homebrew links.
- [ ] 4.3 After the next release, verify a Homebrew installation installs that release with "Check for Updates…", both Homebrew links still start the new version, and `brew upgrade` does not replace the app with the same version.
