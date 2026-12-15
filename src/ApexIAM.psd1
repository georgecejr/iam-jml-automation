@{
    RootModule        = 'ApexIAM.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = '0f100a24-963d-4cde-8e51-00c95414402a'
    Author            = 'georgecejr'
    Copyright         = '(c) 2026 georgecejr'
    Description       = 'Joiner, mover, and leaver automation for the Apex Technologies Active Directory lab.'
    PowerShellVersion = '5.1'
    RequiredModules   = @('ActiveDirectory')
    FunctionsToExport = @(
        'Get-ApexDepartmentConfig',
        'Get-ApexEmployeeState',
        'Write-ApexAuditLog',
        'Test-ApexUserExists',
        'Test-ApexOUExists',
        'Test-ApexGroupExists',
        'New-ApexEmployee',
        'Move-ApexEmployee',
        'Remove-ApexEmployee'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
    PrivateData       = @{
        PSData = @{
            Tags       = @('ActiveDirectory', 'IAM', 'PowerShell', 'JML')
            ProjectUri = 'https://github.com/georgecejr/iam-jml-automation'
            LicenseUri = 'https://github.com/georgecejr/iam-jml-automation/blob/main/LICENSE'
        }
    }
}
