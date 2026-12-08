# Design

## Context

See `docs/security-review.md` for the findings. The changes are local and do not affect stored items.

## Goals / Non-Goals

**Goals:** a user is not led to keep a weaker policy, and dialog text cannot be laid out by an argument.

**Non-Goals:** approval for `add`. A new name releases nothing, and an approval would not tell the user who created an earlier one.

## Decisions

- **Spaces are escaped, not collapsed.** Collapsing would show a different argument from the one that runs.
- **Only paths with `.` or `..` are resolved.** Removing the components as text is wrong when a directory is a symlink. Resolving every path would replace short paths such as `/opt/homebrew/bin/gh` with long ones.
- **An unrecognized policy deletes with the default approval.** Deletion releases nothing. Requiring a fingerprint would block deletion on a Mac without one.
- **The version is a constant in the code.** `Bundle.main` does not work through the link, so `bundle.sh` takes the bundle version from the built program.

## Risks / Trade-offs

- [An older build deletes a secret of a newer, stricter policy with the default approval] -> Accepted. It releases no value.
- [Many long names can still hide one name in a dialog] -> Not addressed. The README says to read all names.
