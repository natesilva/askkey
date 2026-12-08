public enum Skill {
    public static let document = """
        ---
        name: askkey
        description: Use secrets that are stored with askkey (API tokens, passwords) in commands. Each use shows the user an approval dialog on their Mac. Use when a command needs a credential and `askkey` is installed.
        ---

        # askkey

        askkey keeps secrets in the macOS keychain. macOS releases a secret only after the user
        approves a dialog that names it. You cannot approve it for them.

        ## Use a secret

        1. Run `askkey list` to find the name. It shows no dialog.
        2. Before you run a command that shows a dialog, tell the user the exact command and the
           secret names. Then run it.
        3. Prefer `exec` to `get`:

           ```sh
           askkey exec --env GH_TOKEN=github-token -- gh pr create
           ```

           Repeat `--env` for more secrets. One dialog covers them all, so use one command
           instead of several. Keep the command short, because the user reads it in the dialog.

        The command waits up to 60 seconds for the user. Allow for that in your time limit.

        ## Rules

        - Keep secret values out of your output and out of files. Use `askkey get` only to pipe
          the value directly into a program that reads it from standard input, such as
          `askkey get registry-token | docker login --username me --password-stdin`. The value
          must never reach you, a file, or a command whose output you read.
        - Do not run a program that prints its environment, such as `env`.
        - If the user does not approve, or does not answer in time, stop and ask the user. Do not
          retry the command.
        - Never look for another way to get a secret that was not released. This includes the
          `security` command, configuration files, shell history, and other processes.
        - Do not add, replace, or delete a secret unless the user asks. To add one, ask the user to
          run `askkey add NAME` and type the value there. Do not ask for the value in the chat.

        ## Limits

        `exec` keeps a value out of your transcript. It gives no other protection: the program that
        receives the value can print, store, or send it, and other processes can possibly read its
        environment. Tell the user to cancel any dialog that they did not expect.

        ## Exit statuses

        Messages from askkey start with `askkey:`. After `exec` starts the program, the exit status
        is the program's own. A status without an `askkey:` message therefore comes from the program.

        | Status | Meaning | What to do |
        |---|---|---|
        | 64 | invalid input | correct the command |
        | 65 | the secret can no longer be read | ask the user to delete it and add it again |
        | 66 | there is no secret with that name | check `askkey list` |
        | 69 | approval is not possible now | stop and tell the user |
        | 73 | the name already exists | stop and ask the user |
        | 75 | no answer within 60 seconds | stop and ask the user, do not retry |
        | 77 | the user did not approve | stop and ask the user, do not retry |
        | 1 | another failure | report the message |

        """
}
