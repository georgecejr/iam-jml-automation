# Joiner workflow

## Objective

Create one employee the same way every time: the right OU, the right department attributes, a temporary password, and one department group.

## Checks before any write

1. Reject a password shorter than 8 characters. The domain password policy still applies on top of that check.
2. Reject a username or user principal name that already exists.
3. Confirm the department OU and department group exist.
4. If the display name is already used in that OU, qualify the CN with the username.

The password parameter is a `SecureString`. The audit text redacts a `password=` assignment if one is ever passed into the details field. The temporary password is not written to the log, and the account is set to change it at next logon.

## Write sequence

1. Create the user in the department OU with display name, UPN, mail, department, title, and description.
2. Add the user to the department group.
3. Append a `JOINER_CREATE` success record.

If step 2 fails after step 1, the module disables the new account and writes `JOINER_COMPENSATION`. An audit-log failure after a successful group assignment does not disable the account. The operator confirms the workflow once. The directory cmdlets underneath are not prompted a second time.

`-WhatIf` creates nothing. It appends a `PENDING` record.

## Lab result

Five accounts were provisioned. This capture is the state before Sarah Johnson's transfer, so her department is still HR.

![Provisioned sample employees](../evidence/joiner/lab-capture-06.webp)

| Employee | Account | OU at provisioning |
|---|---|---|
| Sarah Johnson | `sjohnson` | `OU=HR` |
| Michael Chen | `mchen` | `OU=IT` |
| David Wilson | `dwilson` | `OU=Finance` |
| Emily Davis | `edavis` | `OU=Engineering` |
| James Brown | `jbrown` | `OU=Security` |

```powershell
$SecurePassword = Read-Host "Temporary password" -AsSecureString
New-ApexEmployee `
    -FirstName "Taylor" `
    -LastName "Morgan" `
    -Username "tmorgan" `
    -Department "Engineering" `
    -Title "Software Engineer" `
    -Password $SecurePassword `
    -WhatIf
```
