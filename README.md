# askkey

Keychain secrets that scripts and agents cannot read until you approve. Each use shows a dialog that names the secrets. Download the latest zip from the [releases page](https://github.com/natesilva/askkey/releases).

With the `security` command, any process of your user can read a keychain item after you select "Always Allow". askkey stores its own items, and macOS itself requires your approval before it releases one.

## Use

The development build is installed as `askkey-dev`. The examples use `askkey`.

```sh
askkey set GITHUB_TOKEN                      # type the value twice at a hidden prompt
printf '%s' 'value' | askkey set API_KEY     # or give it on standard input
askkey list                                  # names, no dialog
askkey get GITHUB_TOKEN                      # writes the value to standard output
askkey run --env GITHUB_TOKEN -- sh -c 'test -n "$GITHUB_TOKEN" && echo set'
printf '%s' 'new' | askkey set API_KEY       # replaces the value of API_KEY after you approve
askkey remove API_KEY                        # also: askkey rm API_KEY, askkey delete API_KEY
```

`run` runs a program with secrets in its environment, so that a value does not appear in your terminal or in the transcript of an AI agent. The secret name is also the variable name. Repeat `--env` to give several secrets. One dialog covers all of them.

A name has 1 to 128 characters: an ASCII letter or `_` first, then ASCII letters, digits, or `_`.

If you like a shorter command, add `alias ak=askkey` to your shell configuration.

## Backup and restore

`export` writes every secret into one Apple Encrypted Archive (AEA) that your passphrase protects:

```sh
askkey export secrets.aea    # type a passphrase twice at a hidden prompt
askkey import secrets.aea    # type the passphrase; restores every secret
```

The export needs one approval dialog that states the number of secrets before anything is written.
A name without an extension gets `.aea` added. The file holds the names, values, and dates as JSON
inside the encrypted archive. If a write fails, askkey removes the incomplete file. If the export
stops by a signal (for example Ctrl-C), an incomplete file can remain. `import` cannot open it.
Delete it and export again. The removal on failure is a convenience, not a protection.

Use a long, unique passphrase, and keep it with the file in your password manager. A lost
passphrase makes the file dead: nothing recovers it. Keep the file out of cloud-synced
folders, and delete it after a successful import if you do not want a copy at rest.

**Warning: a password reset done outside System Settings empties the data protection
keychain.** For example, a password change with `dscl` is such a reset. At the next login,
macOS replaces that keychain with an empty one, every app's items in it are lost, and only
the export file remains. A password change inside System Settings does not do this.

A Mac without askkey decrypts the file with the `aea` tool that macOS includes. The archive
format needs a password of at least 20 bytes. If your passphrase has fewer than 20 bytes
(most ASCII characters are one byte, and accented letters take two or more), askkey appends the
text `.askkey-backup` to it. In that case, type the passphrase followed by `.askkey-backup`
as the password: for the passphrase `blue-harbor`, the password is `blue-harbor.askkey-backup`.
A passphrase of 20 bytes or more is used as typed. askkey accepts up to 256 bytes.

Work in a private folder, because the password file and the decrypted JSON hold your secrets in
plain text. The commands below create a folder that only you can open, and remove it afterwards:

```sh
(
umask 077
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
printf '%s' 'PASSWORD' > "$work/password"
aea decrypt -i secrets.aea -o "$work/secrets.json" -password "$work/password"
cat "$work/secrets.json"
)
```

Replace `PASSWORD` with your passphrase, followed by `.askkey-backup` when it has fewer than
20 bytes. `secrets.json` holds every name and value as readable text.

| Failure | Time Machine full-disk restore | Export file |
|---|---|---|
| Dead or erased Mac | restores the disk as it was; items come back if the account and password are unchanged | works |
| Same Mac, keybag broken by an out-of-band password reset | does not help: the backed-up keychain files only open with the password lineage that made them | works |
| Replacement Mac | does not help: items are bound to the old device | works |
| Fresh user account on the same Mac | does not help | works |

`import` stores each secret with fresh macOS protection on the machine it runs on. One
approval covers the whole restore; the dialog states how many secrets the file holds and
names the ones it will replace (the list shows the replaced names that fit, then "And N more.").
Refusing it stores nothing. A failed write skips only that secret, and the report says so.
Re-running after an interruption stores the rest.

## Window

Open askkey from an Applications folder. The window manages your secrets without a terminal.

| Action | How | Approval |
|---|---|---|
| List | The sidebar shows the name of each secret. | none |
| Add | Select **Add Secret**, then enter a name and a value. | none |
| Show | Select a secret, then select the eye button. The value appears in the window. | one dialog |
| Copy | Select a secret, then select **Copy**. The value goes to the clipboard. | one dialog |
| Replace value | Select **Replace Value…** and enter the new value. | one dialog |
| Delete | Select **Delete Secret** in the toolbar. | one dialog |

The window hides a shown value after 30 seconds, when you select another secret, when you switch to another app, and when you close the window. A copy of a value that is already shown needs no new dialog.

The sidebar lists names in alphabetical order.

The detail pane shows the creation date and the modification date of the selected secret. The modification date is the time of the last value replacement. An import gives restored secrets new dates on this Mac.

Values are single-line text. The window value fields keep one line, and pasted line breaks are not kept. `askkey set` rejects a value with line breaks, NUL characters, or bytes that are not text.

While you have no secrets, the window shows the steps to install the command line tool and the agent skill. To see those steps later, select **Setup** at the bottom of the sidebar.

The window shows only the secrets of its own build. The development build and the release build have separate secrets.

## AI agents

askkey has a skill with instructions for AI agents. To install it, open askkey from an Applications folder and turn on the skill for each agent that you use. To uninstall it for one agent, turn the skill off.

askkey detects an agent by its directory in your home folder. If no directory of a choice exists, the window shows "Not detected" for that choice. If you installed an agent and askkey does not detect it, start the agent one time and open the Setup page again.

| Choice | Detected by | Link that is created |
|---|---|---|
| Claude Code | `~/.claude` | `~/.claude/skills/askkey` |
| Codex, OpenCode, Pi | `~/.codex`, `~/.config/opencode`, `~/.pi`, or `~/.agents` | `~/.agents/skills/askkey` |
| Hermes Agent | `~/.hermes` | `~/.hermes/skills/askkey` |

The link points into the app, so an app update also updates the skill. For other agents, `askkey --skill` prints the `SKILL.md` document.

The instructions help a cooperative agent. They do not add protection.

## Approval

macOS decides how you approve. It offers Touch ID, your login password, and Apple Watch if you enabled it. askkey adds no method and removes none.

## What askkey does not protect

askkey guarantees one thing: **no stored value is released without your approval.** The dialog on your Mac names the secrets. Batch dialogs name the set: `export` states how many secrets and the file, and `import` names the secrets it will replace, as many as fit followed by "And N more." The dialogs of `get`, `run`, `set`, `remove`, and the window name each of their secrets.

- **Read each dialog.** Any process can run askkey and hope that you approve. Read every name in it, and cancel a dialog that you do not expect.
- **Adding needs no approval.** A process can create a secret under a name before you do, with a value that it chooses. If `askkey set NAME` shows a replace dialog for a secret that you did not store, cancel it, run `askkey remove NAME`, then run `askkey set NAME` again. A process that can control the window can also add a secret there.
- **A shown value can be captured.** A screenshot, a screen recording, or a process with Accessibility permission can read a value that the window shows. The window hides the value, but it cannot prevent a capture.
- **A copied value stays on the clipboard.** Other processes can read the clipboard, and a clipboard history app may keep a copy. The window does not clear the clipboard. It keeps the value on this Mac and marks it as concealed, which history apps usually skip.
- **A watch approval is blind.** The watch shows only the name of your Mac and the askkey icon. It does not show which secret or operation you approve. A process can ask while you are away from the screen, also to delete a secret or to replace its value. If you did not expect a request, do not approve it.
- **The caller is not identified.** A dialog does not say which process asked. A request that arrives over SSH appears on the screen of your Mac and looks the same as a local request.
- **A released value is not protected.** The program that receives it can keep or send it. While a `run` program runs, other processes of your user can possibly read its environment.
- **The program is not verified.** The caller of `run` controls the environment, the working directory, and the configuration of the program, and can change files in locations that your user can write. For example, a changed `GH_HOST` sends a token elsewhere, and the dialog looks the same. askkey removes only `DYLD_` variables.
- **The installed files can be replaced.** A process of your user can replace the app or its link. A replacement cannot read stored secrets itself, but it can capture a value that you type into `set`, run the signed program for a `get` at a time when you expect a dialog and keep the output, and change the instructions that `--skill` prints.
- **Your password can approve.** A process with Accessibility permission that knows your password can possibly type it into the dialog.
- **Names are not confidential.** Any process can list them. Keychain Access also shows them, and a process that is permitted to control Keychain Access can delete them there without an approval.
- **Your signing identity matters.** A process that can sign programs with your developer certificate can make one that uses askkey's items. macOS still asks you, but that program writes the dialog text.

## Exit statuses

Messages from askkey start with `askkey:`. After `run` starts a program, the status is that of the program.

| Status | Meaning |
|---|---|
| 0 | success |
| 64 | invalid input |
| 65 | the secret can no longer be read; delete it and set it again |
| 66 | there is no secret with that name |
| 69 | approval is not possible |
| 75 | no answer within 60 seconds |
| 77 | you did not approve |
| 1 | another failure |

## Install

1. Download `askkey-<version>.zip` from the [releases page](https://github.com/natesilva/askkey/releases), unzip it, and move `askkey.app` to `/Applications`.
2. Open the app and select **Install Command Line Tool**.

This creates the commands `askkey` and `ak` in `~/.local/bin`, which askkey creates when it is missing.
Make sure that `~/.local/bin` is on your `PATH`. For example, add this line to your shell configuration:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

A name that another program already uses is not changed. The app does not change your shell configuration.

Instead of the links, you can add `/Applications/askkey.app/Contents/MacOS` to your `PATH`. The `askkey` link in that folder runs the command line tool. The `askkey-app` program opens the window.

## Requirements to build from source

- macOS 15 or later
- Xcode
- [mise](https://mise.jdx.dev)
- An Apple Developer account

## Build settings

askkey must be signed with a provisioning profile of your own team, because the profile authorizes its keychain access group.

1. In the Apple Developer portal, create an App ID for the development build. Select no capabilities.
2. Create a "macOS App Development" profile for that App ID, and include your Mac.
3. Save the profile as `profiles/askkey_dev.provisionprofile`.

The defaults in `mise.toml` are for the author's team. To replace them, create `mise.local.toml`:

```toml
[env]
ASKKEY_TEAM_ID = "YOURTEAMID"
ASKKEY_RELEASE_ID = "com.example.askkey"
ASKKEY_DEV_ID = "com.example.askkey.dev"
```

| Setting | Meaning |
|---|---|
| `ASKKEY_TEAM_ID` | your Team ID |
| `ASKKEY_RELEASE_ID` | identifier of the release build; the development build refuses to use it |
| `ASKKEY_DEV_ID` | identifier of the development build |
| `ASKKEY_DEV_PROFILE` | path of the development provisioning profile |
| `ASKKEY_DEV_IDENTITY` | signing certificate for the development build |
| `ASKKEY_RELEASE_PROFILE` | path of the Developer ID provisioning profile |
| `ASKKEY_RELEASE_IDENTITY` | signing certificate for the release build |

For a release build, also create an App ID for `ASKKEY_RELEASE_ID` and a "Developer ID" profile for it, saved as `profiles/askkey_release.provisionprofile`.

## Build and install

```sh
mise trust
mise run test
mise run install:dev
```

`install:dev` copies `askkey-dev.app` to `~/Applications` and links `~/.local/bin/askkey-dev` to the command line tool inside it. `~/.local/bin` must be on your `PATH`.

```sh
askkey-dev --help
```

The release build installs as `askkey`, with its own secrets:

```sh
mise run install:release
askkey --help
```

`install:release` does not notarize, so use that copy only on your own Mac. It also links `~/.local/bin/askkey` to the command line tool. The app window and the command line tool use separate names, so opening one never starts the other.

## Make a release

Notarization needs credentials once. Create an app-specific password at account.apple.com, then run:

```sh
xcrun notarytool store-credentials askkey-notary --apple-id YOU@example.com --team-id YOURTEAMID
```

Then:

```sh
mise run release
```

The command runs the tests, builds for Apple silicon and Intel, signs, uploads the app to Apple for notarization, and writes `dist/askkey-<version>.zip`. The Intel version was run only under Rosetta, not on Intel hardware.
