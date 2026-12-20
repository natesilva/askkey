---
name: askkey
description: Use secrets that are stored with askkey (API tokens, passwords) in commands. Each use shows the user an approval dialog on their Mac. Use when a command needs an API token, password, or other credential, or when the user mentions askkey.
---

# askkey

askkey keeps secrets in the macOS keychain. macOS releases a secret only after the user
approves a dialog that names it. You cannot approve it for them.

## Use a secret

1. Run `askkey list` to find the name. It shows no dialog. If your shell cannot find `askkey`,
   use the full path: `~/.local/bin/askkey`, `/opt/homebrew/bin/askkey`, or
   `/usr/local/bin/askkey`.
2. Before you run a command that shows a dialog, tell the user the exact command and the
   secret names. Then run it.
3. Prefer `run` to `get`:

   ```sh
   askkey run --env GITHUB_TOKEN -- gh pr create
   ```

   Repeat `--env` for more secrets. One dialog covers them all, so use one command
   instead of several. Keep the command short, because the user reads it in the dialog.

The command waits up to 60 seconds for the user. Allow for that in your time limit.

## Give the value to the program

`run` sets an environment variable that has the same name as the secret. `--env` cannot give
it a different name. Your own shell does not have the value, so `$NAME` in your command line
does not expand to the secret.

- If the program reads a variable with a different name, set that variable in a shell that
  `run` starts. Use single quotes, so that your own shell does not expand the name:

  ```sh
  askkey run --env GITHUB_TOKEN -- sh -c 'GH_TOKEN="$GITHUB_TOKEN" exec gh pr create'
  ```

- If `curl` needs the value in a header, let `curl` read the variable. No shell is necessary,
  and the value does not appear in the argument list of `curl`:

  ```sh
  askkey run --env API_TOKEN -- curl --variable %API_TOKEN \
    --expand-header 'Authorization: Bearer {{API_TOKEN}}' https://api.example.com/user
  ```

## Rules

- Keep secret values out of your output and out of files. Use `askkey get` only to pipe
  the value directly into a program that reads it from standard input, such as
  `askkey get REGISTRY_TOKEN | docker login --username me --password-stdin`. The value
  must never reach you, a file, or a command whose output you read. A pipeline reports the
  exit status of its last program, so look for an `askkey:` message.
- Do not run a program that prints its environment, such as `env`. Do not use options that
  print the value, such as `curl --verbose`, `curl --trace`, or `set -x`.
- If the user does not approve, or does not answer in time, stop and ask the user. Do not
  retry the command.
- Never look for another way to get a secret that was not released. This includes the
  `security` command, configuration files, shell history, and other processes.
- Do not store, replace, or delete a secret unless the user asks. To store or replace one, ask
  the user to run `askkey set NAME` in their terminal and type the value there. Do not ask for
  the value in the chat. To delete one, use `askkey remove NAME`, which shows a dialog.
- Do not run `askkey export` or `askkey import`. The user must type a passphrase, so ask the
  user to run these commands.
- A name has ASCII letters, digits, and `_`, and does not start with a digit.
- Values are single-line text. `askkey set` rejects values with line breaks, NUL characters, or
  bytes that are not text. A credential with line breaks, such as a private key, does not fit.

## Limits

`run` keeps a value out of your transcript. It gives no other protection: the program that
receives the value can print, store, or send it, and other processes can possibly read its
environment. Tell the user to cancel any dialog that they did not expect.

## Exit statuses

Messages from askkey start with `askkey:`. After `run` starts the program, the exit status
is the program's own. A status without an `askkey:` message therefore comes from the program.

| Status | Meaning | What to do |
|---|---|---|
| 64 | invalid input | correct the command |
| 65 | the secret can no longer be read | ask the user to delete it and set it again |
| 66 | there is no secret with that name | check `askkey list` |
| 69 | approval is not possible now | stop and tell the user |
| 75 | no answer within 60 seconds | stop and ask the user, do not retry |
| 77 | the user did not approve | stop and ask the user, do not retry |
| 1 | another failure | report the message |
