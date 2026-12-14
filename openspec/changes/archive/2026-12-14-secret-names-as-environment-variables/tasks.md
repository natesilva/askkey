# Tasks

## 1. Name rule

- [x] 1.1 Change `SecretName` so that a name matches `[A-Za-z_][A-Za-z0-9_]*` and has 1 to 128 characters, and update the message key in `Resources/en.lproj/Localizable.strings`; verify `swift test --filter SecretNameTests` runs.
- [x] 1.2 Update `SecretNameTests` to accept `a`, `GITHUB_TOKEN`, `_private`, and a 128-character name, and to reject `github-token`, `a/b`, `.hidden`, `1A`, `-leading`, an empty name, and a 129-character name; verify `mise exec -- swift test --filter SecretNameTests` passes.

## 2. Run delivery

- [x] 2.1 Change `RunRequest` to `variables: [SecretName]`, remove `Variable` and the split on `=`, build one `SecretName` for each `--env` value, refuse a `DYLD_` prefix, and write `environment[name.description]`; verify `mise exec -- swift test --filter RunRequestTests` runs.
- [x] 2.2 Update `RunRequestTests` to accept `["GITHUB_TOKEN"]`, reject `["github-token"]` and `["DYLD_INSERT_LIBRARIES"]`, and show that a repeated name produces one access name and one environment entry; verify `mise exec -- swift test --filter RunRequestTests` passes.
- [x] 2.3 Change the `Run` option help and value name to `NAME`; verify `askkey run --help` shows `--env NAME` and `askkey run --env github-token -- /usr/bin/true` exits with status 64 without a dialog.

## 3. Window and command-line copy

- [x] 3.1 Add a `SecretsModelTests` case that rejects `github-token` in the add form and keeps the stored list unchanged; verify `mise exec -- swift test --filter SecretsModelTests` passes.
- [x] 3.2 Check the `set`, `run`, and window text for any statement of the old name rule, and update it; verify that `askkey set --help`, `askkey run --help`, and the add form state no name rule, and that `askkey set github-token` fails with status 64 and prints the new rule.

## 4. Documentation

- [x] 4.1 Update the examples and the name rule in `README.md`; verify every command in the Use section uses `--env NAME` and an upper-case name.
- [x] 4.2 Update the example in `Resources/skills/askkey/SKILL.md` to `askkey run --env GITHUB_TOKEN -- gh pr create`, and add the same string to the `SkillTests` assertions; verify `mise exec -- swift test --filter SkillTests` passes and `askkey --skill` prints the new example.
- [x] 4.3 Update the `DYLD_` line in `docs/security-checklist.md`; verify the command reads `askkey run --env DYLD_INSERT_LIBRARIES -- /bin/ls` and returns status 64.

## 5. Migration

- [x] 5.1 With the current installed build, remove the three stored names that the new rule rejects (`backup-roundtrip`, `demo/typed-twice`, `example-secret`), as the user chose deletion over migration; verify `askkey-dev list` shows only names that match `[A-Za-z_][A-Za-z0-9_]*`.

## 6. Integration

- [x] 6.1 Run `mise exec -- swift test`; verify every suite passes.
- [x] 6.2 Run `mise run install:dev`, then verify `askkey-dev set TEST_TOKEN`, `askkey-dev run --env TEST_TOKEN -- /bin/sh -c 'test -n "$TEST_TOKEN"'` exits 0, and `askkey-dev run --env test-token -- /usr/bin/true` exits 64.
- [x] 6.3 Accept the unit-test coverage for the export and import round trip with a new name (`archiveRoundTripReturnsTheSamePayload` and the import tests), because the archive format does not change and the passphrase prompt needs an interactive terminal; verify the full suite passes.
