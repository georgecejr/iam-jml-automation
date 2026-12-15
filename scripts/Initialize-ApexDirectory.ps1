#Requires -Version 5.1
<#
.SYNOPSIS
    Creates the Apex Technologies OU tree and department security groups.
.DESCRIPTION
    Idempotent. Existing OUs and groups are left in place and reported.
    New OUs are protected from accidental deletion.
    Does not create user accounts or passwords.
.EXAMPLE
    .\scripts\Initialize-ApexDirectory.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = "High")]
param()

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory -ErrorAction Stop

$DomainDN = (Get-ADDomain -ErrorAction Stop).DistinguishedName
$RootName = "ApexTechnologies"
$RootDN = "OU=$RootName,$DomainDN"

$TopLevel = @(
    "Users",
    "Groups",
    "Computers",
    "ServiceAccounts",
    "DisabledAccounts"
)
$Departments = @(
    @{ Name = "HR"; Group = "GG_HR" },
    @{ Name = "IT"; Group = "GG_IT" },
    @{ Name = "Finance"; Group = "GG_Finance" },
    @{ Name = "Engineering"; Group = "GG_Engineering" },
    @{ Name = "Security"; Group = "GG_Security" }
)

function Add-ApexOu {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Path
    )

    $Dn = "OU=$Name,$Path"
    try {
        Get-ADOrganizationalUnit -Identity $Dn -ErrorAction Stop | Out-Null
        Write-Host "Already exists: $Dn" -ForegroundColor Yellow
        return
    }
    catch [Microsoft.ActiveDirectory.Management.ADIdentityNotFoundException] {
        New-ADOrganizationalUnit -Name $Name -Path $Path -ProtectedFromAccidentalDeletion $true -ErrorAction Stop
        Write-Host "Created: $Dn" -ForegroundColor Green
    }
}

if ($PSCmdlet.ShouldProcess($RootDN, "Ensure Apex Technologies directory structure")) {
    Add-ApexOu -Name $RootName -Path $DomainDN

    foreach ($Name in $TopLevel) {
        Add-ApexOu -Name $Name -Path $RootDN
    }

    $UsersDn = "OU=Users,$RootDN"
    foreach ($Department in $Departments) {
        Add-ApexOu -Name $Department.Name -Path $UsersDn
    }

    Write-Host "Apex Technologies OU structure created." -ForegroundColor Green
    Get-ADOrganizationalUnit -Filter * |
        Where-Object { $_.DistinguishedName -like "*$RootName*" } |
        Select-Object Name, DistinguishedName |
        Format-Table -AutoSize

    $GroupsDn = "OU=Groups,$RootDN"
    foreach ($Department in $Departments) {
        $GroupName = $Department.Group
        try {
            Get-ADGroup -Identity $GroupName -ErrorAction Stop | Out-Null
            Write-Host "Already exists: $GroupName" -ForegroundColor Yellow
        }
        catch [Microsoft.ActiveDirectory.Management.ADIdentityNotFoundException] {
            New-ADGroup `
                -Name $GroupName `
                -SamAccountName $GroupName `
                -GroupCategory Security `
                -GroupScope Global `
                -Path $GroupsDn `
                -Description "Department access for $($Department.Name)." `
                -ErrorAction Stop
            Write-Host "Created: $GroupName" -ForegroundColor Green
        }
    }

    $LogDirectory = "C:\Apex-IAM\Logs"
    if (-not (Test-Path -LiteralPath $LogDirectory)) {
        New-Item -Path $LogDirectory -ItemType Directory -Force | Out-Null
    }

    Write-Host "Department security group setup complete." -ForegroundColor Cyan
    Get-ADGroup -Filter * -SearchBase $GroupsDn |
        Select-Object Name, GroupCategory, GroupScope |
        Format-Table -AutoSize
}
