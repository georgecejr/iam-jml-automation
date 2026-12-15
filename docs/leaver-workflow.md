# Leaver workflow

## Objective

Remove a departing employee's department access and keep the directory object for the administrative record.

## Demonstrated scenario

Michael Chen (`mchen`), Systems Administrator in IT, was offboarded on 14 December 2026.

Verified end state:

- `Enabled` is false
- Distinguished name is `CN=Michael Chen,OU=DisabledAccounts,OU=ApexTechnologies,DC=cybergeorge,DC=local`
- Title `Systems Administrator` and department `IT` are still on the object
- `GG_IT` no longer lists `mchen`
- `GG_IT` lists Sarah Johnson, which is the mover outcome
- Transcript `C:\Apex-IAM\Logs\Leaver-mchen-20261214-194347.txt` records the success lines

![Account state and IT group after offboarding](../evidence/leaver/lab-capture-08.webp)

![Transcript file written under C:\Apex-IAM\Logs](../evidence/leaver/lab-capture-09.webp)

The transcript content below includes the success lines from the run. The text `TERMINATION WORKFLOW FAILED` appears in that capture because it is one of the strings the session searched for in the script source. The executed status lines above it are the `SUCCESS` records, and the closing line is `Termination workflow completed.`

![Transcript lines for the mchen offboarding](../evidence/leaver/lab-capture-10.webp)

## Sequence

1. Confirm `OU=DisabledAccounts` exists.
2. Disable the account if it is enabled.
3. When this call performs the disable, set Description to a dated retention note.
4. Remove Apex department groups. Domain Users and other non-Apex groups are not removed.
5. Move the object into `OU=DisabledAccounts` if it is not already there.
6. Write `LEAVER_TERMINATION`.

A second run against an account that is already disabled, removed from the Apex groups, and sitting in `OU=DisabledAccounts` does not rewrite the description.

The function does not delete the user. It also does not end VPN sessions, cloud tokens, or application sessions.

## Transcript handling

During the lab session, the directory changes had already completed when `finally` was typed at the prompt. PowerShell reported that `finally` is not a command. The account state was still correct, as the following query shows.

![Prompt error after the workflow had completed, then the disabled account query](../evidence/leaver/lab-capture-07.webp)

`scripts/Invoke-ApexLeaver.ps1` owns the transcript. `Stop-Transcript` runs in `finally`, including when the workflow throws, so the operator does not close the transcript by hand. The file name follows the lab pattern `Leaver-<username>-<yyyyMMdd-HHmmss>.txt`.

```powershell
.\scripts\Invoke-ApexLeaver.ps1 -Username "mchen" -Reference "REQ-1042"
```

The leaver confirms before it changes the directory. If that confirmation is declined, the script says the termination was not applied instead of reporting completion.
