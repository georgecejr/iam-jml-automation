# IAM JML Automation - Active Directory validation
# Compatible with Windows PowerShell 5.1.
# Read-only checks. This script does not modify Active Directory.

$ErrorActionPreference = "Stop"

Import-Module ActiveDirectory -ErrorAction Stop
Import-Module (Join-Path $PSScriptRoot "..\src\ApexIAM.psd1") -Force -ErrorAction Stop

function Invoke-ApexCheck {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][scriptblock]$Check
    )

    try {
        $Result = & $Check
        if ($Result -eq $true) {
            Write-Host "[PASS] $Name" -ForegroundColor Green
            return $true
        }

        Write-Host "[FAIL] $Name" -ForegroundColor Red
        return $false
    }
    catch {
        Write-Host "[FAIL] $Name`: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

Write-Host "`n=== APEX IAM VALIDATION ===" -ForegroundColor Cyan

$Core = @(
    @{ Name = "Sarah Johnson exists"; Check = { Test-ApexUserExists -Identity "sjohnson" } },
    @{ Name = "Michael Chen exists"; Check = { Test-ApexUserExists -Identity "mchen" } },
    @{ Name = "Sarah is enabled"; Check = { (Get-ADUser -Identity "sjohnson").Enabled -eq $true } },
    @{ Name = "Michael is disabled"; Check = { (Get-ADUser -Identity "mchen").Enabled -eq $false } },
    @{ Name = "Sarah belongs to IT"; Check = {
        $Members = @(Get-ADGroupMember -Identity "GG_IT" | Where-Object { $_.SamAccountName -eq "sjohnson" })
        $Members.Count -gt 0
    } },
    @{ Name = "Michael removed from IT"; Check = {
        $Members = @(Get-ADGroupMember -Identity "GG_IT" | Where-Object { $_.SamAccountName -eq "mchen" })
        $Members.Count -eq 0
    } },
    @{ Name = "HR group exists"; Check = { Test-ApexGroupExists -Identity "GG_HR" } },
    @{ Name = "IT group exists"; Check = { Test-ApexGroupExists -Identity "GG_IT" } },
    @{ Name = "DisabledAccounts OU exists"; Check = {
        $DomainDN = (Get-ADDomain).DistinguishedName
        Test-ApexOUExists -DistinguishedName "OU=DisabledAccounts,OU=ApexTechnologies,$DomainDN"
    } },
    @{ Name = "Audit log exists"; Check = { Test-Path -LiteralPath "C:\Apex-IAM\Logs\ApexIAM-Audit.jsonl" } }
)

$CoreFailed = 0
foreach ($Test in $Core) {
    if (-not (Invoke-ApexCheck -Name $Test.Name -Check $Test.Check)) {
        $CoreFailed++
    }
}

$CorePassed = $Core.Count - $CoreFailed
Write-Host "Passed: $CorePassed" -ForegroundColor Green
Write-Host "Failed: $CoreFailed" -ForegroundColor Red
Write-Host "Total:  $($CorePassed + $CoreFailed)"

Write-Host "`n=== EXTENDED LAB STATE CHECKS ===" -ForegroundColor Cyan

$DomainDN = (Get-ADDomain).DistinguishedName
$RootDN = "OU=ApexTechnologies,$DomainDN"

$Extended = @(
    @{ Name = "Michael is in DisabledAccounts"; Check = {
        (Get-ADUser -Identity "mchen").DistinguishedName -like "*,OU=DisabledAccounts,$RootDN"
    } },
    @{ Name = "Michael title retained"; Check = {
        (Get-ADUser -Identity "mchen" -Properties Title).Title -eq "Systems Administrator"
    } },
    @{ Name = "Michael department retained"; Check = {
        (Get-ADUser -Identity "mchen" -Properties Department).Department -eq "IT"
    } },
    @{ Name = "Sarah removed from HR group"; Check = {
        $Members = @(Get-ADGroupMember -Identity "GG_HR" | Where-Object { $_.SamAccountName -eq "sjohnson" })
        $Members.Count -eq 0
    } },
    @{ Name = "David Wilson exists"; Check = { Test-ApexUserExists -Identity "dwilson" } },
    @{ Name = "Emily Davis exists"; Check = { Test-ApexUserExists -Identity "edavis" } },
    @{ Name = "James Brown exists"; Check = { Test-ApexUserExists -Identity "jbrown" } },
    @{ Name = "Finance group exists"; Check = { Test-ApexGroupExists -Identity "GG_Finance" } },
    @{ Name = "Engineering group exists"; Check = { Test-ApexGroupExists -Identity "GG_Engineering" } },
    @{ Name = "Security group exists"; Check = { Test-ApexGroupExists -Identity "GG_Security" } },
    @{ Name = "HR OU exists"; Check = { Test-ApexOUExists -DistinguishedName "OU=HR,OU=Users,$RootDN" } },
    @{ Name = "IT OU exists"; Check = { Test-ApexOUExists -DistinguishedName "OU=IT,OU=Users,$RootDN" } },
    @{ Name = "Finance OU exists"; Check = { Test-ApexOUExists -DistinguishedName "OU=Finance,OU=Users,$RootDN" } },
    @{ Name = "Engineering OU exists"; Check = { Test-ApexOUExists -DistinguishedName "OU=Engineering,OU=Users,$RootDN" } },
    @{ Name = "Security OU exists"; Check = { Test-ApexOUExists -DistinguishedName "OU=Security,OU=Users,$RootDN" } }
)

$ExtendedFailed = 0
foreach ($Test in $Extended) {
    if (-not (Invoke-ApexCheck -Name $Test.Name -Check $Test.Check)) {
        $ExtendedFailed++
    }
}

$ExtendedPassed = $Extended.Count - $ExtendedFailed
Write-Host "Passed: $ExtendedPassed" -ForegroundColor Green
Write-Host "Failed: $ExtendedFailed" -ForegroundColor Red
Write-Host "Total:  $($ExtendedPassed + $ExtendedFailed)"

$Failed = $CoreFailed + $ExtendedFailed
if ($Failed -gt 0) {
    throw "IAM validation completed with $Failed failure(s)."
}

Write-Host "`nALL IAM VALIDATION TESTS PASSED." -ForegroundColor Green
