#Requires -Version 5.1

Import-Module ActiveDirectory -ErrorAction Stop

$script:ApexAuditLogPath = "C:\Apex-IAM\Logs\ApexIAM-Audit.jsonl"

function Get-ApexDomainDn {
    (Get-ADDomain -ErrorAction Stop).DistinguishedName
}

function Get-ApexRootDn {
    "OU=ApexTechnologies,$(Get-ApexDomainDn)"
}

function Get-ApexDisabledAccountsDn {
    "OU=DisabledAccounts,$(Get-ApexRootDn)"
}

function Protect-ApexAuditText {
    param([string]$Text)

    if ([string]::IsNullOrEmpty($Text)) {
        return ""
    }

    return ($Text -replace '(?i)(password\s*[:=]\s*)\S+', '$1[redacted]')
}

function Get-ApexDepartmentConfig {
    <#
    .SYNOPSIS
        Returns the OU and security group used for each Apex department.
    .DESCRIPTION
        Builds distinguished names from the domain the session is bound to,
        so the same module can run in another lab domain without edited paths.
    #>
    [CmdletBinding()]
    param()

    $RootOU = Get-ApexRootDn

    return @{
        HR = @{
            OU    = "OU=HR,OU=Users,$RootOU"
            Group = "GG_HR"
        }
        IT = @{
            OU    = "OU=IT,OU=Users,$RootOU"
            Group = "GG_IT"
        }
        Finance = @{
            OU    = "OU=Finance,OU=Users,$RootOU"
            Group = "GG_Finance"
        }
        Engineering = @{
            OU    = "OU=Engineering,OU=Users,$RootOU"
            Group = "GG_Engineering"
        }
        Security = @{
            OU    = "OU=Security,OU=Users,$RootOU"
            Group = "GG_Security"
        }
    }
}

function Write-ApexAuditLog {
    <#
    .SYNOPSIS
        Appends one JSON Lines audit record for an identity change.
    .DESCRIPTION
        Records UTC time, actor, computer, action, result, and a correlation id.
        Password assignments in the details text are redacted before the write.
        The file is a local operational log, not a tamper-proof store.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet("INFO", "WARNING", "ERROR")]
        [string]$Level,

        [Parameter(Mandatory)]
        [string]$Action,

        [Parameter(Mandatory)]
        [string]$TargetUser,

        [Parameter(Mandatory)]
        [ValidateSet("SUCCESS", "FAILED", "PENDING")]
        [string]$Result,

        [string]$Details = "",

        [string]$CorrelationId = [guid]::NewGuid().ToString(),

        [string]$Reference = "",

        [string]$LogPath = $script:ApexAuditLogPath
    )

    $Directory = Split-Path -Path $LogPath -Parent
    if (-not (Test-Path -LiteralPath $Directory)) {
        New-Item -Path $Directory -ItemType Directory -Force | Out-Null
    }

    $Record = [PSCustomObject]@{
        TimestampUTC  = [DateTime]::UtcNow.ToString("o")
        CorrelationId = $CorrelationId
        Level         = $Level
        Action        = $Action
        TargetUser    = $TargetUser
        Result        = $Result
        Actor         = "$env:USERDOMAIN\$env:USERNAME"
        Computer      = $env:COMPUTERNAME
        Reference     = $Reference
        Details       = (Protect-ApexAuditText -Text $Details)
    }

    $Json = $Record | ConvertTo-Json -Compress -Depth 5
    Add-Content -LiteralPath $LogPath -Value $Json -Encoding UTF8 -ErrorAction Stop
}

function Test-ApexUserExists {
    <#
    .SYNOPSIS
        Returns $true when the Active Directory user exists.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Identity
    )

    try {
        Get-ADUser -Identity $Identity -ErrorAction Stop | Out-Null
        return $true
    }
    catch [Microsoft.ActiveDirectory.Management.ADIdentityNotFoundException] {
        return $false
    }
}

function Test-ApexOUExists {
    <#
    .SYNOPSIS
        Returns $true when the organizational unit exists.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$DistinguishedName
    )

    try {
        Get-ADOrganizationalUnit -Identity $DistinguishedName -ErrorAction Stop | Out-Null
        return $true
    }
    catch [Microsoft.ActiveDirectory.Management.ADIdentityNotFoundException] {
        return $false
    }
}

function Test-ApexGroupExists {
    <#
    .SYNOPSIS
        Returns $true when the Active Directory group exists.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Identity
    )

    try {
        Get-ADGroup -Identity $Identity -ErrorAction Stop | Out-Null
        return $true
    }
    catch [Microsoft.ActiveDirectory.Management.ADIdentityNotFoundException] {
        return $false
    }
}

function Test-ApexSecurePassword {
    param(
        [Parameter(Mandatory)]
        [Security.SecureString]$Password
    )

    $Bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)
    try {
        $Length = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($Bstr).Length
    }
    finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($Bstr)
    }

    if ($Length -lt 8) {
        throw "Password must be at least 8 characters. The domain password policy still applies."
    }
}

function Get-ApexEmployeeState {
    <#
    .SYNOPSIS
        Returns identity, placement, and Apex department-group membership for one account.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('^[a-zA-Z0-9._-]{3,20}$')]
        [string]$Username
    )

    $User = Get-ADUser -Identity $Username -Properties Department, Title, Description, EmailAddress -ErrorAction Stop
    $ApexGroups = @(
        (Get-ApexDepartmentConfig).Values |
            ForEach-Object { $_.Group }
    )
    $Membership = @(
        Get-ADPrincipalGroupMembership -Identity $Username -ErrorAction Stop |
            Where-Object { $ApexGroups -contains $_.Name } |
            Select-Object -ExpandProperty Name
    )

    [PSCustomObject]@{
        Username           = $User.SamAccountName
        Name               = $User.Name
        Department         = $User.Department
        Title              = $User.Title
        Enabled            = [bool]$User.Enabled
        DistinguishedName  = $User.DistinguishedName
        EmailAddress       = $User.EmailAddress
        Description        = $User.Description
        DepartmentGroups   = $Membership
    }
}

function Resolve-ApexAccountName {
    param(
        [Parameter(Mandatory)]
        [string]$DisplayName,

        [Parameter(Mandatory)]
        [string]$Username,

        [Parameter(Mandatory)]
        [string]$Path
    )

    $Escaped = $DisplayName.Replace("'", "''")
    $Taken = @(
        Get-ADObject -Filter "Name -eq '$Escaped'" -SearchBase $Path -ErrorAction Stop
    )
    if ($Taken.Count -eq 0) {
        return $DisplayName
    }

    return "$DisplayName ($Username)"
}

function New-ApexEmployee {
    <#
    .SYNOPSIS
        Creates an employee account, places it in the department OU, and grants the department group.
    .DESCRIPTION
        Rejects duplicate usernames and missing OU or group targets before it writes.
        The password is a SecureString and is not written to the audit log.
        If the account is created and group assignment then fails, the new account is disabled.
        -WhatIf makes no directory change. It still appends a PENDING audit record.
    .PARAMETER Password
        Temporary password. The account is required to change it at next logon.
    .PARAMETER Reference
        Optional change or request id stored on the audit record.
    .EXAMPLE
        $SecurePassword = Read-Host "Temporary password" -AsSecureString
        New-ApexEmployee -FirstName "Taylor" -LastName "Morgan" -Username "tmorgan" -Department "Engineering" -Title "Software Engineer" -Password $SecurePassword -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = "High")]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern("^[A-Za-z][A-Za-z '\-]{0,40}$")]
        [string]$FirstName,

        [Parameter(Mandatory)]
        [ValidatePattern("^[A-Za-z][A-Za-z '\-]{0,40}$")]
        [string]$LastName,

        [Parameter(Mandatory)]
        [ValidatePattern('^[a-zA-Z0-9._-]{3,20}$')]
        [string]$Username,

        [Parameter(Mandatory)]
        [ValidateSet("HR", "IT", "Finance", "Engineering", "Security")]
        [string]$Department,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Title,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [Security.SecureString]$Password,

        [string]$Reference = ""
    )

    $CorrelationId = [guid]::NewGuid().ToString()
    $Created = $false
    $Grouped = $false

    try {
        Test-ApexSecurePassword -Password $Password

        $Config = (Get-ApexDepartmentConfig)[$Department]

        if (Test-ApexUserExists -Identity $Username) {
            throw "Username '$Username' already exists."
        }

        if (-not (Test-ApexOUExists -DistinguishedName $Config.OU)) {
            throw "Destination OU does not exist: $($Config.OU)"
        }

        if (-not (Test-ApexGroupExists -Identity $Config.Group)) {
            throw "Department group does not exist: $($Config.Group)"
        }

        $DisplayName = "$FirstName $LastName"
        $AccountName = Resolve-ApexAccountName -DisplayName $DisplayName -Username $Username -Path $Config.OU
        $Upn = "$Username@$((Get-ADDomain -ErrorAction Stop).DNSRoot)"
        $UpnEscaped = $Upn.Replace("'", "''")
        $UpnTaken = @(Get-ADUser -Filter "UserPrincipalName -eq '$UpnEscaped'" -ErrorAction Stop)
        if ($UpnTaken.Count -gt 0) {
            throw "User principal name '$Upn' is already in use."
        }

        if ($PSCmdlet.ShouldProcess($DisplayName, "Create AD account and add to $($Config.Group)")) {
            New-ADUser `
                -Name $AccountName `
                -GivenName $FirstName `
                -Surname $LastName `
                -DisplayName $DisplayName `
                -SamAccountName $Username `
                -UserPrincipalName $Upn `
                -EmailAddress $Upn `
                -Department $Department `
                -Title $Title `
                -Description "Apex IAM joiner. Department: $Department." `
                -Path $Config.OU `
                -AccountPassword $Password `
                -Enabled $true `
                -ChangePasswordAtLogon $true `
                -Confirm:$false `
                -ErrorAction Stop

            $Created = $true

            Add-ADGroupMember -Identity $Config.Group -Members $Username -Confirm:$false -ErrorAction Stop
            $Grouped = $true

            Write-ApexAuditLog `
                -Level "INFO" `
                -Action "JOINER_CREATE" `
                -TargetUser $Username `
                -Result "SUCCESS" `
                -CorrelationId $CorrelationId `
                -Reference $Reference `
                -Details "Created $Department employee; added to $($Config.Group)."

            Write-Host "JOINER SUCCESS: $DisplayName [$CorrelationId]" -ForegroundColor Green
            return $true
        }
        else {
            Write-ApexAuditLog `
                -Level "INFO" `
                -Action "JOINER_CREATE" `
                -TargetUser $Username `
                -Result "PENDING" `
                -CorrelationId $CorrelationId `
                -Reference $Reference `
                -Details "WhatIf or confirmation declined; no directory change was made."
            return $false
        }
    }
    catch {
        $ErrorMessage = $_.Exception.Message

        if ($Created -and -not $Grouped) {
            try {
                Disable-ADAccount -Identity $Username -Confirm:$false -ErrorAction Stop
                Write-ApexAuditLog `
                    -Level "WARNING" `
                    -Action "JOINER_COMPENSATION" `
                    -TargetUser $Username `
                    -Result "SUCCESS" `
                    -CorrelationId $CorrelationId `
                    -Reference $Reference `
                    -Details "Account disabled after group assignment failed."
            }
            catch {
                $ErrorMessage += " Compensation also failed: $($_.Exception.Message)"
            }
        }

        try {
            Write-ApexAuditLog `
                -Level "ERROR" `
                -Action "JOINER_CREATE" `
                -TargetUser $Username `
                -Result "FAILED" `
                -CorrelationId $CorrelationId `
                -Reference $Reference `
                -Details $ErrorMessage
        }
        catch {
            $ErrorMessage += " Audit write failed: $($_.Exception.Message)"
        }

        throw "Joiner workflow failed: $ErrorMessage"
    }
}

function Move-ApexEmployee {
    <#
    .SYNOPSIS
        Transfers an enabled employee to another department.
    .DESCRIPTION
        Grants the destination group before removing the previous Apex department
        groups, then updates title and department and moves the object.
        A disabled account is rejected. Re-running against the same department
        refreshes title and placement without removing the destination group.
        Directory updates are not transactional. A mid-workflow failure can leave
        a partial transfer, which is written to the audit log.
    .EXAMPLE
        Move-ApexEmployee -Username "sjohnson" -NewDepartment "IT" -NewTitle "IT Support Specialist" -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = "High")]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('^[a-zA-Z0-9._-]{3,20}$')]
        [string]$Username,

        [Parameter(Mandatory)]
        [ValidateSet("HR", "IT", "Finance", "Engineering", "Security")]
        [string]$NewDepartment,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$NewTitle,

        [string]$Reference = ""
    )

    $CorrelationId = [guid]::NewGuid().ToString()

    try {
        $User = Get-ADUser -Identity $Username -Properties Department, Title -ErrorAction Stop
        if (-not $User.Enabled) {
            throw "Cannot transfer a disabled account."
        }

        $Target = (Get-ApexDepartmentConfig)[$NewDepartment]
        if (-not (Test-ApexOUExists -DistinguishedName $Target.OU)) {
            throw "Destination OU does not exist: $($Target.OU)"
        }
        if (-not (Test-ApexGroupExists -Identity $Target.Group)) {
            throw "Destination group does not exist: $($Target.Group)"
        }

        $ApexGroups = @((Get-ApexDepartmentConfig).Values | ForEach-Object { $_.Group })
        $CurrentGroups = @(
            Get-ADPrincipalGroupMembership -Identity $Username -ErrorAction Stop |
                Where-Object { $ApexGroups -contains $_.Name }
        )
        $PreviousDepartment = if ([string]::IsNullOrWhiteSpace($User.Department)) { "unspecified" } else { $User.Department }

        if ($PSCmdlet.ShouldProcess($Username, "Transfer to $NewDepartment; update OU, title, and group access")) {
            $AlreadyInTarget = @($CurrentGroups | Where-Object { $_.Name -eq $Target.Group })
            if ($AlreadyInTarget.Count -eq 0) {
                Add-ADGroupMember -Identity $Target.Group -Members $Username -Confirm:$false -ErrorAction Stop
            }

            Set-ADUser -Identity $Username -Department $NewDepartment -Title $NewTitle -Confirm:$false -ErrorAction Stop

            $CurrentUser = Get-ADUser -Identity $Username -ErrorAction Stop
            if ($CurrentUser.DistinguishedName -notlike "*,$($Target.OU)") {
                Move-ADObject -Identity $CurrentUser.DistinguishedName -TargetPath $Target.OU -Confirm:$false -ErrorAction Stop
            }

            foreach ($Group in $CurrentGroups) {
                if ($Group.Name -ne $Target.Group) {
                    Remove-ADGroupMember -Identity $Group.Name -Members $Username -Confirm:$false -ErrorAction Stop
                }
            }

            Write-ApexAuditLog `
                -Level "INFO" `
                -Action "MOVER_TRANSFER" `
                -TargetUser $Username `
                -Result "SUCCESS" `
                -CorrelationId $CorrelationId `
                -Reference $Reference `
                -Details "Transferred from $PreviousDepartment to $NewDepartment; title: $NewTitle."

            Write-Host "MOVER SUCCESS: $Username -> $NewDepartment [$CorrelationId]" -ForegroundColor Green
            return $true
        }
        else {
            Write-ApexAuditLog `
                -Level "INFO" `
                -Action "MOVER_TRANSFER" `
                -TargetUser $Username `
                -Result "PENDING" `
                -CorrelationId $CorrelationId `
                -Reference $Reference `
                -Details "WhatIf or confirmation declined; no directory change was made."
            return $false
        }
    }
    catch {
        $Message = $_.Exception.Message
        try {
            Write-ApexAuditLog `
                -Level "ERROR" `
                -Action "MOVER_TRANSFER" `
                -TargetUser $Username `
                -Result "FAILED" `
                -CorrelationId $CorrelationId `
                -Reference $Reference `
                -Details "Transfer may be partially applied. Inspect attributes, OU, and group membership. Error: $Message"
        }
        catch {
            $Message += " Audit write failed: $($_.Exception.Message)"
        }

        throw "Mover workflow failed: $Message"
    }
}

function Remove-ApexEmployee {
    <#
    .SYNOPSIS
        Disables an employee, removes Apex department groups, and retains the object.
    .DESCRIPTION
        Does not delete the account. Department and title stay on the object so the
        last role remains visible. A short disable note is written to Description
        only when this call disables the account. Running it again is safe: an
        account that is already disabled, ungrouped, and located in DisabledAccounts
        is left in place.
        This does not revoke sessions outside this domain.
    .EXAMPLE
        Remove-ApexEmployee -Username "mchen" -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = "High")]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('^[a-zA-Z0-9._-]{3,20}$')]
        [string]$Username,

        [string]$Reference = ""
    )

    $CorrelationId = [guid]::NewGuid().ToString()

    try {
        $User = Get-ADUser -Identity $Username -Properties Enabled, Department, Title -ErrorAction Stop
        $DisabledOU = Get-ApexDisabledAccountsDn

        if (-not (Test-ApexOUExists -DistinguishedName $DisabledOU)) {
            throw "DisabledAccounts OU does not exist: $DisabledOU"
        }

        $ApexGroups = @((Get-ApexDepartmentConfig).Values | ForEach-Object { $_.Group })

        if ($PSCmdlet.ShouldProcess($Username, "Disable account, remove Apex department groups, and move to DisabledAccounts")) {
            if ($User.Enabled) {
                Disable-ADAccount -Identity $Username -Confirm:$false -ErrorAction Stop
                $When = [DateTime]::UtcNow.ToString("yyyy-MM-dd")
                $Note = "Disabled $When. Apex department groups removed. Account retained in DisabledAccounts."
                Set-ADUser -Identity $Username -Description $Note -Confirm:$false -ErrorAction Stop
            }

            $CurrentGroups = @(
                Get-ADPrincipalGroupMembership -Identity $Username -ErrorAction Stop |
                    Where-Object { $ApexGroups -contains $_.Name }
            )
            foreach ($Group in $CurrentGroups) {
                Remove-ADGroupMember -Identity $Group.Name -Members $Username -Confirm:$false -ErrorAction Stop
            }

            $CurrentUser = Get-ADUser -Identity $Username -ErrorAction Stop
            if ($CurrentUser.DistinguishedName -notlike "*,$DisabledOU") {
                Move-ADObject -Identity $CurrentUser.DistinguishedName -TargetPath $DisabledOU -Confirm:$false -ErrorAction Stop
            }

            Write-ApexAuditLog `
                -Level "INFO" `
                -Action "LEAVER_TERMINATION" `
                -TargetUser $Username `
                -Result "SUCCESS" `
                -CorrelationId $CorrelationId `
                -Reference $Reference `
                -Details "Account disabled, Apex department groups removed, and account moved to DisabledAccounts. Title retained."

            Write-Host "LEAVER SUCCESS: $Username [$CorrelationId]" -ForegroundColor Green
            return $true
        }
        else {
            Write-ApexAuditLog `
                -Level "INFO" `
                -Action "LEAVER_TERMINATION" `
                -TargetUser $Username `
                -Result "PENDING" `
                -CorrelationId $CorrelationId `
                -Reference $Reference `
                -Details "WhatIf or confirmation declined; no directory change was made."
            return $false
        }
    }
    catch {
        $Message = $_.Exception.Message
        try {
            Write-ApexAuditLog `
                -Level "ERROR" `
                -Action "LEAVER_TERMINATION" `
                -TargetUser $Username `
                -Result "FAILED" `
                -CorrelationId $CorrelationId `
                -Reference $Reference `
                -Details "Offboarding may be partially applied. Inspect account status, group membership, and OU. Error: $Message"
        }
        catch {
            $Message += " Audit write failed: $($_.Exception.Message)"
        }

        throw "Leaver workflow failed: $Message"
    }
}

Export-ModuleMember -Function `
    Get-ApexDepartmentConfig, `
    Get-ApexEmployeeState, `
    Write-ApexAuditLog, `
    Test-ApexUserExists, `
    Test-ApexOUExists, `
    Test-ApexGroupExists, `
    New-ApexEmployee, `
    Move-ApexEmployee, `
    Remove-ApexEmployee
