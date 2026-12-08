# Design

## Context

The release app is a hand-assembled bundle with one executable, which is the command line tool. Its keychain access comes from the provisioning profile in the bundle. `Bundle.main` does not find the bundle when the program is started through a link.

## Goals / Non-Goals

**Goals:** a downloaded app that Gatekeeper accepts and that installs its own command. A structure that a later secret manager window can use.

**Non-Goals:** a privileged helper, an updater, an installer package.

## Decisions

### One executable for the window and the command
The program opens the window when it has no arguments and its parent is `launchd`, and otherwise runs the command. A later window that reads secrets then has the same keychain access without a second signed program.

Rejected: a separate window executable. A provisioning profile is expected to authorize only the main program of a bundle, so a second one would need its own nested app. This is not tested.

The bundle is a normal app, without `LSUIElement`. With that setting, macOS did not bring the window to the front, also after a double-click in Finder. A command run creates no application object, so it gets no Dock icon.

### A user folder first, then `/usr/local/bin`
`~/.local/bin` or `~/bin` need no password and are used when they are on the `PATH`. Otherwise the links go to `/usr/local/bin`, which is on the default `PATH`, so the commands work without a change to shell configuration. Creating them runs a shell command with administrator approval through `NSAppleScript`.

The administrator step is not a security measure, and no document or window text presents it as one.

The command that runs as root is a constant string with no inserted input. It therefore links only to `/Applications/askkey.app`.

### The PATH comes from the login shell
An app opened by Finder does not have the shell's `PATH`. The app takes the user's shell from the account record and runs it as an interactive login shell, so that both profile files and files such as `.zshrc` apply. The shell runs `/usr/bin/printenv PATH` between two marker strings, which separate the value from other output of those files. Input is `/dev/null`, and the app ends the shell after 5 seconds. If this fails, the user folders count as not on the `PATH`.

### Links only to an installed app
Links to an app in a download folder, or in a temporary location that macOS chooses for a downloaded app, would stop working. Installation is therefore offered only from `/Applications` or `~/Applications`.

### Release script
`scripts/release.sh` runs the tests, calls `bundle.sh release` for both architectures, submits with `notarytool` and a stored credential profile, checks that the status is `Accepted`, staples, checks with `spctl`, and then writes `dist/askkey-<version>.zip`.

## Risks / Trade-offs

- [The binary that can read secrets now contains window code] -> The window calls no keychain function in this change. Review the new code before a release is published.
- [Code that runs as the user replaces the link or the app] -> Accepted, as for any command of a shell. The README states it.
- [Window detection, reading the shell's PATH, or the administrator prompt does not work as expected in a hardened app] -> Task group 1 proves all three before other work.
- [The PATH of a new terminal differs, for example when configuration depends on the terminal program] -> The window shows the folder it used.
- [The Intel version cannot be tested on Intel hardware] -> Run it with Rosetta, and state that Intel is untested.
