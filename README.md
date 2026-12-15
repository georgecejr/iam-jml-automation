# IAM JML Automation

PowerShell automation for the joiner, mover, and leaver lifecycle in Active Directory. The workflows create an employee, transfer that employee between departments, and disable the account when the person leaves, without deleting the directory object.

The lab run was performed on Windows Server 2022 domain controller `APEX-DC01` in `cybergeorge.local`. The read-only validation captured from that directory reported **10 passed, 0 failed**.

## What the lab demonstrated

| Event | Account | Result verified in the directory |
|---|---|---|
| Joiner | Five sample employees | Each account was created in its department OU |
| Mover | `sjohnson`, HR to IT | Sarah Johnson is enabled and is a member of `GG_IT` |
| Leaver | `mchen` | Michael Chen is disabled, removed from `GG_IT`, and located in `OU=DisabledAccounts` |
| Validation | `Test-ApexIAM.ps1` | 10 passed, 0 failed |

Sample accounts used in the lab:

| Employee | Account | Starting department | Title |
|---|---|---|---|
| Sarah Johnson | `sjohnson` | HR | HR Specialist, later IT Support Specialist |
| Michael Chen | `mchen` | IT | Systems Administrator |
| David Wilson | `dwilson` | Finance | Financial Analyst |
| Emily Davis | `edavis` | Engineering | Software Engineer |
| James Brown | `jbrown` | Security | SOC Analyst |

Passwords for these accounts are not stored in this repository.

## Lab evidence

The console captures below are from the build on 14 December 2026. The full set is indexed in [evidence/README.md](evidence/README.md).

`APEX-DC01` joined to `cybergeorge.local` before the static address was applied:

![APEX-DC01 identity on cybergeorge.local](evidence/environment/lab-capture-01.webp)

Organizational units under `OU=ApexTechnologies`:

![Apex Technologies organizational units](evidence/environment/lab-capture-04.webp)

Global security groups for each department:

![Department security groups](evidence/environment/lab-capture-05.webp)

Initial joiner result. Sarah Johnson is still in HR in this capture; the transfer comes later:

![Five provisioned employees](evidence/joiner/lab-capture-06.webp)

Leaver result. Michael Chen is disabled in `OU=DisabledAccounts`. Sarah Johnson is the member shown in `GG_IT`:

![Disabled account and IT group membership](evidence/leaver/lab-capture-08.webp)

Final validation run:

![Validation output, 10 passed and 0 failed](evidence/validation/lab-capture-11.webp)

## How the workflows behave

**Joiner.** `New-ApexEmployee` checks the username, user principal name, department OU, and department group before it writes. The password is a `SecureString`. The account must change that password at next logon. If the account is created and the group assignment then fails, the module disables the new account and records that compensation.

**Mover.** `Move-ApexEmployee` grants the destination group before it removes the previous Apex department group, then updates the title, department, and OU. A disabled account is rejected. Active Directory does not apply these updates as one transaction. If a later step fails, the audit record says the transfer may be partial.

**Leaver.** `Remove-ApexEmployee` disables the account, removes Apex department groups, and moves the object to `OU=DisabledAccounts`. It does not delete the user. Title and department stay on the object so the last role is still visible. A disable note is written to the description when this function is the call that disables the account.

`-WhatIf` and `-Confirm` are supported. `-WhatIf` does not change the directory. It does append a `PENDING` audit record so the preview is traceable. Child directory cmdlets are called with `-Confirm:$false` only after the workflow itself has already been confirmed, so the operator is asked once.

## Directory design

```text
OU=ApexTechnologies
├── OU=Users
│   ├── OU=HR
│   ├── OU=IT
│   ├── OU=Finance
│   ├── OU=Engineering
│   └── OU=Security
├── OU=Groups
├── OU=Computers
├── OU=ServiceAccounts
└── OU=DisabledAccounts
```

| Group | Department |
|---|---|
| `GG_HR` | Human Resources |
| `GG_IT` | Information Technology |
| `GG_Finance` | Finance |
| `GG_Engineering` | Engineering |
| `GG_Security` | Security |

`scripts/Initialize-ApexDirectory.ps1` creates this tree and these groups. It is safe to run again: objects that already exist are reported and left alone. New OUs are protected from accidental deletion. The script does not create users.

## Lab environment

| Item | Value |
|---|---|
| Hypervisor | VMware Workstation |
| Guest | Windows Server 2022 |
| Domain controller | `APEX-DC01` |
| DNS domain | `cybergeorge.local` |
| NetBIOS | `CYBERGEORGE` |
| Server address | `192.168.225.10/24` |
| DNS | `192.168.225.10` |
| Shell | Windows PowerShell 5.1 |

The address above is the static configuration applied on `Ethernet0` after the initial DHCP lease. Treat the network values as a record of this lab, not as addresses to copy onto another host. Build notes and the addressing captures are in [docs/architecture.md](docs/architecture.md).

```mermaid
flowchart TD
    A["Operator"] --> B["Windows PowerShell 5.1"]
    B --> C["ApexIAM module"]
    C --> D["Active Directory module"]
    D --> E["APEX-DC01"]
    E --> F["cybergeorge.local"]
    C --> G["JSONL audit log"]
    B --> H["Test-ApexIAM.ps1"]
```

## Usage

Run from an elevated Windows PowerShell 5.1 session on a host that has the Active Directory module and permission to manage the Apex OUs and groups.

```powershell
.\scripts\Initialize-ApexDirectory.ps1 -WhatIf
Import-Module .\src\ApexIAM.psd1 -Force

$SecurePassword = Read-Host "Temporary password" -AsSecureString
New-ApexEmployee `
    -FirstName "Taylor" `
    -LastName "Morgan" `
    -Username "tmorgan" `
    -Department "Engineering" `
    -Title "Software Engineer" `
    -Password $SecurePassword `
    -Reference "REQ-1001" `
    -WhatIf

Move-ApexEmployee -Username "sjohnson" -NewDepartment "IT" -NewTitle "IT Support Specialist" -WhatIf
.\scripts\Invoke-ApexLeaver.ps1 -Username "mchen" -Reference "REQ-1042"
.\tests\Test-ApexIAM.ps1
```

Remove `-WhatIf` only when the preview matches the directory you intend to change. `Invoke-ApexLeaver.ps1` records a transcript under `C:\Apex-IAM\Logs` and calls `Stop-Transcript` from a `finally` block.

## Module

| Function | Purpose |
|---|---|
| `Get-ApexDepartmentConfig` | Department OU and group map for the current domain |
| `Get-ApexEmployeeState` | Account placement and Apex department-group membership |
| `New-ApexEmployee` | Joiner |
| `Move-ApexEmployee` | Mover |
| `Remove-ApexEmployee` | Leaver. Disables and retains the account |
| `Write-ApexAuditLog` | Appends one JSON Lines record |
| `Test-ApexUserExists` | User existence check |
| `Test-ApexOUExists` | OU existence check |
| `Test-ApexGroupExists` | Group existence check |

Workflow detail:

- [Joiner](docs/joiner-workflow.md)
- [Mover](docs/mover-workflow.md)
- [Leaver](docs/leaver-workflow.md)
- [Controls and limits](docs/security-controls.md)
- [Validation](docs/testing-and-validation.md)

## Audit log

Default path: `C:\Apex-IAM\Logs\ApexIAM-Audit.jsonl`

Each line includes `TimestampUTC`, `CorrelationId`, `Level`, `Action`, `TargetUser`, `Result`, `Actor`, `Computer`, `Reference`, and `Details`. A password assignment written into the details text is redacted before the append. One joiner, mover, or leaver call uses the same correlation id for its success, compensation, and failure records.

```json
{
  "TimestampUTC": "2026-12-15T00:43:47.0000000Z",
  "CorrelationId": "7c1a0c3e-1f4b-4a6d-9c2e-0b5d6e7f8091",
  "Level": "INFO",
  "Action": "LEAVER_TERMINATION",
  "TargetUser": "mchen",
  "Result": "SUCCESS",
  "Actor": "CYBERGEORGE\\Administrator",
  "Computer": "APEX-DC01",
  "Reference": "REQ-1042",
  "Details": "Account disabled, Apex department groups removed, and account moved to DisabledAccounts. Title retained."
}
```

The example shows the record shape. It is not a copy of a secret-bearing log. The file is local and can be edited by anyone who can write to that folder. Forward it if the directory needs a retained, access-controlled history.

## Validation

`tests/Test-ApexIAM.ps1` is read-only. The first ten checks are the set captured in the screenshot:

1. Sarah Johnson exists.
2. Michael Chen exists.
3. Sarah is enabled.
4. Michael is disabled.
5. Sarah belongs to `GG_IT`.
6. Michael is not in `GG_IT`.
7. `GG_HR` exists.
8. `GG_IT` exists.
9. `OU=DisabledAccounts` exists.
10. The audit log file exists.

The script then checks placement, Michael's retained title and department, Sarah's removal from `GG_HR`, the other three sample accounts, and the remaining department OUs and groups. Those extra checks are not part of the captured 10/0 run. The assertions are tied to this lab's sample identities. Change them before pointing the script at a different directory.

## Repository layout

```text
iam-jml-automation/
├── README.md
├── LICENSE
├── src/
│   ├── ApexIAM.psd1
│   └── ApexIAM.psm1
├── scripts/
│   ├── Initialize-ApexDirectory.ps1
│   ├── Invoke-ApexLeaver.ps1
│   └── Run-Validation.ps1
├── tests/
│   └── Test-ApexIAM.ps1
├── docs/
└── evidence/
    ├── environment/
    ├── joiner/
    ├── mover/
    ├── leaver/
    └── validation/
```

## Boundaries

This module manages five department groups in one Active Directory domain. It does not approve requests, review standing access, or administer privileged groups. Disabling the domain account does not, by itself, end a VPN session, a cloud token, or an application session. Those systems need their own revocation step. Mover and leaver changes can stop halfway; the failure record tells the operator to compare the account with the intended end state.

## Technical scope

Active Directory administration, identity lifecycle automation, Windows Server 2022, PowerShell 5.1, organizational unit design, security-group membership, `SecureString` password handling, `ShouldProcess`, structured audit logging, and read-only validation against a live lab directory.
