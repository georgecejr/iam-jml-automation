#Requires -Version 5.1
<#
.SYNOPSIS
    Runs the leaver workflow and closes the PowerShell transcript itself.
.DESCRIPTION
    Start-Transcript and Stop-Transcript stay inside this script.
    Stop-Transcript runs from finally, including when the workflow throws.
    The transcript name matches the lab pattern Leaver-<username>-<yyyyMMdd-HHmmss>.txt.
.EXAMPLE
    .\scripts\Invoke-ApexLeaver.ps1 -Username "mchen" -Reference "REQ-1042"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[a-zA-Z0-9._-]{3,20}$')]
    [string]$Username,

    [string]$Reference = ""
)

$ErrorActionPreference = "Stop"

$ModulePath = Join-Path $PSScriptRoot "..\src\ApexIAM.psd1"
Import-Module $ModulePath -Force -ErrorAction Stop

$LogDirectory = "C:\Apex-IAM\Logs"
if (-not (Test-Path -LiteralPath $LogDirectory)) {
    New-Item -Path $LogDirectory -ItemType Directory -Force | Out-Null
}

$Stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$TranscriptPath = Join-Path $LogDirectory "Leaver-$Username-$Stamp.txt"

Start-Transcript -Path $TranscriptPath -Force | Out-Null
try {
    Write-Host "Starting termination for $Username..."
    $Applied = Remove-ApexEmployee -Username $Username -Reference $Reference
    if ($Applied) {
        Write-Host "Termination workflow completed." -ForegroundColor Green
    }
    else {
        Write-Host "Termination was not applied." -ForegroundColor Yellow
    }
}
finally {
    try {
        Stop-Transcript | Out-Null
    }
    catch {
        Write-Warning "Transcript was already closed: $($_.Exception.Message)"
    }
}
