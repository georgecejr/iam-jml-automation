# Security controls and limits

## Controls in the module

- Joiner passwords are `SecureString` values. The audit redaction removes a `password=` assignment from details text before the line is written.
- Usernames are constrained to 3–20 characters of letters, digits, `.`, `_`, and `-`. Given names and surnames are constrained to letters, spaces, apostrophes, and hyphens.
- Duplicate username and user principal name checks run before account creation.
- Destination OU and group checks run before joiner, mover, and leaver writes.
- `-WhatIf` and `-Confirm` cover the three workflows. Directory cmdlets under an accepted confirmation are called with `-Confirm:$false`, so the operator is not prompted twice.
- A joiner that creates an account and then fails the group assignment disables that account. A later audit-write failure does not.
- The mover grants the new department group before it removes the old one.
- The leaver disables and moves the object. It does not delete it, and it does not remove groups outside the five Apex department groups.
- Title and department remain on a disabled account. The description receives a dated note only on the call that performs the disable.
- Each workflow stamps one correlation id onto every audit line it writes, plus an optional reference id.
- New organizational units from the bootstrap script are protected from accidental deletion.
- The leaver runner closes its transcript in `finally`.

## Limits

- The JSONL file and the transcript are ordinary files on the domain controller. They are not integrity-protected.
- Mover and leaver steps are not one transaction. A failed call can leave a partial change. The failure record says that, and the operator has to compare the object with the requested end state.
- The module does not take a request from an HR system, and it does not implement an approval chain beyond `-Confirm` and the optional reference id.
- It does not manage privileged groups, standing access review, or accounts outside the five departments.
- Disabling the domain account does not revoke VPN sessions, cloud refresh tokens, or application sessions.
- There is no automatic rollback. Re-running a workflow is safe only for the cases the functions already treat as already done: existing username rejection, an existing destination group membership, and an account already parked in `OU=DisabledAccounts`.

## Further hardening

1. Run the workflows as a delegated operator whose rights stop at the Apex user OUs and the five department groups.
2. Require a reference id and keep that id in the ticket system that approved the change.
3. Record the pre-change state and compare it with the post-change state before calling the run successful.
4. Forward the JSONL file to a log store the operator cannot edit.
5. Add an explicit revocation step for VPN, cloud, and application access.
6. Add mocked unit tests beside the live directory checks in `tests/Test-ApexIAM.ps1`.
7. Sign the module and review changes before they are used on a directory that holds real accounts.
