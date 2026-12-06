# Windows PowerShell 5.1+; no WinForms or game files needed.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'nitro_custom_bindings.ps1')
$arrow=Join-Path $PSScriptRoot 'nitro_keys_arrows.txt'
$wasd=Join-Path $PSScriptRoot 'nitro_keys_wasd.txt'
$root=Join-Path ([IO.Path]::GetTempPath()) ('nitro-keys-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try {
    $path=Join-Path $root 'custom.txt'
    foreach ($source in @($arrow,$wasd)) {
        $map=Read-NitroBindings $source
        Save-NitroCustomKeys $path $map $arrow
        $result=Read-NitroBindings $path
        foreach ($key in $map.Keys) {
            if ($map[$key] -cne $result[$key]) { throw "Round-trip mismatch: $key" }
        }
    }
    $map=Read-NitroBindings $arrow
    $map['Shake']='Left Shift, X'
    Save-NitroCustomKeys $path $map $arrow
    if ((Read-NitroBindings $path)['Shake'] -cne 'Left Shift, X') { throw 'Alternate key save failed' }
    $before=[IO.File]::ReadAllText($path)
    foreach ($invalid in @('Up','F10','Escape','INVALID','X,','X, X','')) {
        $map['Shake']=$invalid
        $rejected=$false
        try { Save-NitroCustomKeys $path $map $arrow } catch { $rejected=$true }
        if (-not $rejected -or [IO.File]::ReadAllText($path) -cne $before) { throw "Invalid key accepted or prior profile overwritten: $invalid" }
    }
    foreach ($invalid in @('Up','Return, Mouse Left','')) {
        $map=Read-NitroBindings $arrow
        $map['A']=$invalid
        $rejected=$false
        try { Save-NitroCustomKeys $path $map $arrow } catch { $rejected=$true }
        if (-not $rejected) { throw 'Missing menu aliases or driving key accepted' }
    }
    Write-Host 'NITRO_CUSTOM_BINDINGS_TEST passed presets, alias round trip and invalid input rejection'
} finally { Remove-Item -LiteralPath $root -Recurse -Force }
