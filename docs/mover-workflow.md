# Mover workflow

## Objective

Change department, title, OU, and department-group membership without leaving the employee in the old group, and without removing the old group before the new one is granted.

## Demonstrated scenario

Sarah Johnson (`sjohnson`) moved from HR to IT and became an IT Support Specialist.

There is no separate console capture of the `Move-ApexEmployee` call. The later captures show the end state: Sarah is a member of `GG_IT`, and the leaver validation expects her to be enabled. See [the IT group listing](../evidence/leaver/lab-capture-08.webp) and [the validation run](../evidence/validation/lab-capture-11.webp).

## Sequence

1. Load the account and reject it if it is disabled.
2. Confirm the destination OU and group exist.
3. Record the current Apex department groups.
4. Add the destination group if the user is not already a member.
5. Set the new department and title.
6. Move the object if it is not already in the destination OU.
7. Remove the other Apex department groups.
8. Write `MOVER_TRANSFER` with the previous department, the new department, and the new title.

Granting access before revoking it avoids a window where a successful transfer has no department group. The steps are still separate directory operations. If a later step fails, the audit result is `FAILED` and the details tell the operator to inspect attributes, OU, and membership.

Running the mover again for the same department updates the title and does not remove the destination group.

```powershell
Move-ApexEmployee `
    -Username "sjohnson" `
    -NewDepartment "IT" `
    -NewTitle "IT Support Specialist" `
    -WhatIf
```
