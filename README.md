# askkey

askkey stores API tokens and other secrets in the macOS keychain. Scripts and AI agents can read a secret only after you approve a dialog with Touch ID, your login password, or your Apple Watch.

The regular keychain does not give you this control. After you select "Always Allow" one time, any program that runs under your account can read the item later, for example with the `security` command, and no dialog appears.

## Install

askkey needs macOS 15 or later.

1. Download `askkey-<version>.zip` from the [releases page](https://github.com/natesilva/askkey/releases), unzip it, and move `askkey.app` to `/Applications`.
2. Open the app and click **Install Command Line Tool**.

The app adds the commands `askkey` and `ak` to `~/.local/bin`. If your shell still cannot find `askkey`, add this line to your shell configuration and open a new terminal:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

You can quit the app. The commands work without it.

## Store a secret and use it

Store a token:

```console
$ askkey set GITHUB_TOKEN
Value for GITHUB_TOKEN:
Type it again:
```

Nothing appears on the screen while you type.

Now run a program that needs the token:

```console
$ askkey run --env GITHUB_TOKEN -- gh pr create
```

macOS shows a dialog before the program starts. After you approve it, `gh` runs with `GITHUB_TOKEN` set to the secret. The value does not appear in your terminal or in the transcript of an AI agent.

Any program can ask for a secret this way. The dialog shows which secret it is and which program receives it, so check both before you approve.

<img src="./assets/example-approval.webp" alt="Approval request" width="200">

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

Most commands show one approval dialog. `list` shows none, and `set` shows one only when it replaces a value. `export` and `import` also ask for a passphrase. Keep the passphrase with the file, because the file cannot be opened without it.

A secret name has the form of an environment variable name: it starts with a letter or `_` and continues with letters, digits, or `_`. To give several secrets to `run`, repeat `--env`. One dialog covers all of them.

## The askkey window

Open **askkey** from your Applications folder to add, show, copy, or delete a secret without the terminal. Showing, copying, replacing, and deleting a secret each show the same approval dialog as the command line.

<img src="./assets/example-ui.webp" alt="The askkey window" width="400">

## AI agents

askkey includes a skill that teaches an AI agent how to use a secret without reading it. Open the app, select **Setup**, and turn on the skill for each agent that you use: Claude Code, Codex, OpenCode, Pi, or Hermes Agent. For another agent, `askkey --skill` prints the text of the skill.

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
