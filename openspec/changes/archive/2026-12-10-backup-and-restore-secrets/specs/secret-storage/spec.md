# Spec Delta

## MODIFIED Requirements

### Requirement: Secrets are protected by macOS
Each secret SHALL be stored so that macOS itself requires user presence before it releases the value. Programs outside askkey's access group MUST NOT be able to read the value. Secrets MUST NOT sync to other devices. The export file that the user asks for under the `secret-backup` capability is the one exception: a value leaves the keychain only inside a sealed, passphrase-encrypted disk image, askkey creates the file so that other users of the Mac cannot read it, and the stored keychain items MUST NOT become synchronizable. Stored secrets keep every guarantee in this requirement.

#### Scenario: Another signed program tries to read a secret
- **WHEN** a signed program with a different access group queries a secret that askkey stored
- **THEN** the program does not find the item

#### Scenario: Export file is the only read outside the access group
- **WHEN** another program reads an askkey export file
- **THEN** it sees only the sealed image bytes, and opening the values requires the export passphrase that the user typed at export
