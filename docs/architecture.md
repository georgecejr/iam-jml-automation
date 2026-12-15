# Architecture and lab design

## Components

- Windows Server 2022 domain controller `APEX-DC01`
- Active Directory domain `cybergeorge.local`
- Windows PowerShell 5.1 and the ActiveDirectory module
- `src/ApexIAM.psd1`, the joiner, mover, and leaver module
- `scripts/Initialize-ApexDirectory.ps1`, the OU and group bootstrap
- `tests/Test-ApexIAM.ps1`, read-only checks against the lab identities
- `C:\Apex-IAM\Logs\ApexIAM-Audit.jsonl`, the local JSON Lines log

Department users live under `OU=Users,OU=ApexTechnologies`. Department access is a global security group in `OU=Groups`: `GG_HR`, `GG_IT`, `GG_Finance`, `GG_Engineering`, and `GG_Security`. Disabled employees move to `OU=DisabledAccounts` and stay in the directory.

## Network record

The guest started on a DHCP lease, then received a manual address on `Ethernet0`.

| Stage | Address | DNS |
|---|---|---|
| Initial lease | `192.168.225.128/24` | `192.168.225.254` and `192.168.225.1` |
| Static configuration used by the DC | `192.168.225.10/24` | `192.168.225.10` |

Host identity before the static assignment:

![APEX-DC01 host identity and initial lease](../evidence/environment/lab-capture-01.webp)

Manual address assignment:

![Static IPv4 assignment on Ethernet0](../evidence/environment/lab-capture-02.webp)

Resulting interface configuration. DNS points at the domain controller:

![Interface configuration after the DNS change](../evidence/environment/lab-capture-03.webp)

These addresses belong to this VMware host-only lab. Confirm the adapter name and subnet before reusing the commands on another machine. The repository does not ship a script that changes host IP settings.

## Directory bootstrap

`Initialize-ApexDirectory.ps1` creates the OU tree and the five department groups, then prints the same style of table captured below. A second run reports objects that already exist. New organizational units are protected from accidental deletion. User accounts are created only through `New-ApexEmployee`, so passwords never need to live in the bootstrap script.

![Organizational unit listing](../evidence/environment/lab-capture-04.webp)

![Department group listing](../evidence/environment/lab-capture-05.webp)

## Boundary

The domain controller and the local audit file are inside the lab. Request approval, centralized log retention, privileged-group administration, and application or cloud identities are outside this module. A failure during a mover or leaver leaves a partial change that an operator has to reconcile. The audit record is written to say so.
