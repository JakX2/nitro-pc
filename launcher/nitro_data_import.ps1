# Windows PowerShell 5.1: load the asset importer only for installed builds.
function Initialize-NitroDataImport {
    if (-not ('NitroDataImport' -as [type])) {
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        Add-Type -Path (Join-Path $PSScriptRoot 'NitroDataImport.cs') -ReferencedAssemblies @('System.dll','System.Core.dll','System.Windows.Forms.dll','System.Drawing.dll')
    }
}
function Invoke-NitroDataWizard($owner,[string]$destination) {
    Initialize-NitroDataImport
    return [NitroDataImport]::Wizard($owner,$destination)
}
function Confirm-NitroGameData($owner,[string]$destination) {
    Initialize-NitroDataImport
    if ([NitroDataImport]::IsEmpty($destination)) {
        return Invoke-NitroDataWizard $owner $destination
    }
    # Never overwrite nonempty or manually imported folders.
    [void][NitroDataImport]::Validate($destination)
    return $true
}
