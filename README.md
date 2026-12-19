# askkey

**askkey** stores API tokens and other secrets securely on your Mac. Scripts and AI agents can use a secret only after you approve the request.

A common way to store a secret on macOS is `security add-generic-password`. By default, any program that runs under your account can then read the secret, with no dialog. You can require approval with `-T ""`, but you must type your password, and if you click “Always Allow” one time, the dialog does not appear again.

**askkey** is safer and more convenient:

- Other programs cannot read the stored secrets directly. They must ask **askkey**.
- Every read needs your approval. There is no “Always Allow”.
- You can approve with Touch ID or your Apple Watch. Your login password also works.

**askkey** stores secrets in the macOS data protection keychain, where the system encrypts them and limits access to apps signed for that purpose. Keychain Access does not show these items.

<img src="./assets/example-ui.webp" alt="The askkey window" width="400">

## Install

**askkey** needs macOS 15 or later.

1. Download `askkey-<version>.zip` from the [releases page](https://github.com/natesilva/askkey/releases), unzip it, and move `askkey.app` to `/Applications`.
2. Open the app and click **Install Command Line Tool**.

The app adds the commands `askkey` and `ak` to `~/.local/bin`. If your shell still cannot find `askkey`, add this line to your shell configuration and open a new terminal:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

You can quit the app. The commands work without it.

### Updates

While its window is open, the app checks for a new version at most once a day and asks before it installs one. To check at any time, choose **Check for Updates…** in the app menu. To stop the automatic checks, open **Setup** and turn off **Check for updates automatically**.

A check contacts GitHub (`natesilva.github.io`), and a download comes from `github.com`. The requests contain the version of **askkey** and the language of your Mac, and GitHub sees your network address. They contain no secrets and no data about how you use **askkey**. The `askkey` command never checks for updates, so if you use only the command line, open the app from time to time.

Version 0.3.0 cannot update itself. Install the next version by hand.

## Store a secret and use it

Store a token:

```console
$ askkey set GITHUB_TOKEN
Value for GITHUB_TOKEN: <type it>
Type it again: <type it again>
```

Now run a program that needs the token:

```console
$ askkey run --env GITHUB_TOKEN -- gh pr create
```

macOS shows a dialog before the program starts. After you approve it, `gh` runs with `GITHUB_TOKEN` set to the secret. The value does not appear in your terminal or in the transcript of an AI agent.

<img src="./assets/approval-dialog-macos.webp" alt="Approval request on macOS" width="200">

_On macOS_

<img src="./assets/approval-dialog-watchos.webp" alt="Approval request on an Apple Watch" width="100">

_On Apple Watch_

## Commands

```sh
askkey set GITHUB_TOKEN                        # store a secret, or replace its value
askkey list                                    # print the names of your secrets
askkey get GITHUB_TOKEN                        # write the value to standard output
askkey run --env GITHUB_TOKEN -- gh pr create  # run a program with a secret in its environment
askkey remove GITHUB_TOKEN                     # delete a secret
askkey export secrets.aea                      # write all secrets into one encrypted file
askkey import secrets.aea                      # restore the secrets from that file
```

Most commands show one approval dialog. `list` shows none, and `set` shows one only when it replaces a value. `export` and `import` also ask for a passphrase. Store the passphrase somewhere safe, because the backup cannot be opened without it.

A secret name has the form of an environment variable name: it starts with a letter or `_` and continues with letters, digits, or `_`. To give several secrets to `run`, repeat `--env`. One dialog covers all of them.

## The askkey window

Open **askkey** from your Applications folder to add, show, copy, or delete a secret without the terminal. Showing, copying, replacing, and deleting a secret each show the same approval dialog as the command line.

## AI agents

**askkey** includes a skill that teaches an AI agent how to use a secret without reading it. Open the app, select **Setup**, and turn on the skill for each agent that you use: Claude Code, Codex, OpenCode, Pi, or Hermes Agent. For another agent, `askkey --skill` prints the text of the skill.

## Build from source

You need Xcode, [mise](https://mise.jdx.dev), and an Apple Developer account. [docs/BUILDING.md](docs/BUILDING.md) explains the signing setup.

```sh
mise trust
mise run test
mise run install:dev
```

This installs the command as `askkey-dev`.

## Learn more

The specifications in `openspec/specs/` describe each command and the window in detail.
