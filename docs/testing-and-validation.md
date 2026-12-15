# Testing and validation

## Script

`tests/Test-ApexIAM.ps1` reads Active Directory. It does not create, move, disable, or modify objects.

Run it from an elevated Windows PowerShell 5.1 session on the lab domain controller:

```powershell
.\tests\Test-ApexIAM.ps1
```

`scripts/Run-Validation.ps1` calls the same file. A failing check throws, so the caller stops with a non-zero outcome.

## Captured run

The first ten checks match the console capture: **10 passed, 0 failed**.

![APEX IAM validation, 10 passed and 0 failed](../evidence/validation/lab-capture-11.webp)

| Check | Expected lab state |
|---|---|
| Sarah Johnson exists | `sjohnson` is present |
| Michael Chen exists | `mchen` is present |
| Sarah is enabled | `Enabled` is true |
| Michael is disabled | `Enabled` is false |
| Sarah belongs to IT | `sjohnson` is a member of `GG_IT` |
| Michael removed from IT | `mchen` is not a member of `GG_IT` |
| HR group exists | `GG_HR` is present |
| IT group exists | `GG_IT` is present |
| DisabledAccounts OU exists | `OU=DisabledAccounts,OU=ApexTechnologies,...` |
| Audit log exists | `C:\Apex-IAM\Logs\ApexIAM-Audit.jsonl` |

## Extended checks

After those ten lines, the current script checks facts that the other captures support but that the original ten-line run did not print:

- Michael Chen's distinguished name is under `OU=DisabledAccounts`
- His title is still `Systems Administrator` and his department is still `IT`
- Sarah Johnson is not a member of `GG_HR`
- `dwilson`, `edavis`, and `jbrown` exist
- `GG_Finance`, `GG_Engineering`, and `GG_Security` exist
- The HR, IT, Finance, Engineering, and Security user OUs exist

A future run prints both sections. The screenshot remains the record of the original ten checks only. The fixture names are the lab sample accounts. Replace them before using the script against another directory.
