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
    $a=Read-NitroBindings $arrow
    $w=Read-NitroBindings $wasd
    foreach($case in @(
        @{map=$a;up='W';down='S';left='A';right='D';steerLeft='Left';steerRight='Right';gas='Up';brake='Down';nav='2'},
        @{map=$w;up='Up';down='Down';left='Left';right='Right';steerLeft='A';steerRight='D';gas='W';brake='S';nav='3'}
    )) {
        $m=$case.map
        if($m['Up'] -cne $case.up -or $m['Down'] -cne $case.down -or $m['Left'] -cne $case.left -or $m['Right'] -cne $case.right -or
           $m['Stick Left'] -cne $case.steerLeft -or $m['Stick Right'] -cne $case.steerRight -or
           $m['A'].Split(',')[0].Trim() -cne $case.gas -or $m['B'].Split(',')[0].Trim() -cne $case.brake -or
           $m['Stick Up'] -or $m['Stick Down']) {throw 'Driving and navigation presets mismatch'}
        $payload=Get-NitroCustomArtwork $m ([IO.File]::ReadAllLines($arrow))
        if(-not $payload.EndsWith("|$($case.nav)")) {throw 'Preset navigation glyph mismatch'}
    }
    # Preserve the old saved custom mapping and its IJKL artwork.
    $legacy=Read-NitroBindings $arrow
    $legacy['Up']='I';$legacy['Down']='K';$legacy['Left']='J';$legacy['Right']='L'
    Save-NitroCustomKeys $path $legacy $arrow
    if(-not (Get-NitroCustomArtwork (Read-NitroBindings $path) ([IO.File]::ReadAllLines($arrow))).EndsWith('|1')) {throw 'Legacy custom navigation lost'}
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
    Add-Type -Path (Join-Path $PSScriptRoot 'NitroKeyCapture.cs') -ReferencedAssemblies @('System.Windows.Forms.dll','System.Drawing.dll')
    $cases=@(
        @{scan=0x11;ext=$false;name='W'},@{scan=0x1e;ext=$false;name='A'},@{scan=0x0b;ext=$false;name='0'},
        @{scan=0x48;ext=$true;name='Up'},@{scan=0x48;ext=$false;name='Keypad 8'},
        @{scan=0x1c;ext=$true;name='Keypad Enter'},@{scan=0x1c;ext=$false;name='Return'},
        @{scan=0x36;ext=$false;name='Right Shift'},@{scan=0x1d;ext=$true;name='Right Ctrl'},
        @{scan=0x38;ext=$true;name='Right Alt'},@{scan=0x0f;ext=$false;name='Tab'},
        @{scan=0x53;ext=$true;name='Delete'},@{scan=0x01;ext=$false;name=$null},
        @{scan=0x3b;ext=$false;name=$null}
    )
    foreach($case in $cases) {
        if ([NitroKeyCapture]::Decode($case.scan,$case.ext) -cne $case.name) { throw 'Wrong physical scan-code mapping' }
    }
    # All supported non-mouse keys are covered by capture; unknown scan codes are ignored.
    $capturable=@(for($scan=0;$scan -lt 256;$scan++){foreach($ext in @($false,$true)){[NitroKeyCapture]::Decode($scan,$ext)}}) | Where-Object {$_}
    foreach($name in (Get-NitroBindingNames | Where-Object {$_ -notlike 'Mouse *'})) {
        if ($capturable -cnotcontains $name) { throw "Missing capture key: $name" }
    }
    if ((Get-NitroCapturedBinding 'A' 'W') -cne 'W, Return, Mouse Left') { throw 'Throttle aliases lost' }
    if ((Get-NitroCapturedBinding 'B' 'S') -cne 'S, Backspace, Mouse Right') { throw 'Brake aliases lost' }
    if ((Get-NitroCapturedBinding 'Shake' 'Right Ctrl') -cne 'Right Ctrl') { throw 'Nitro capture failed' }
    $rejected=$false
    try { [void](Get-NitroCapturedBinding 'Shake' 'Return') } catch {$rejected=$true}
    if (-not $rejected) {throw 'Reserved menu key accepted'}
    Write-Host 'NITRO_CUSTOM_BINDINGS_TEST passed presets, alias round trip, physical keyboard decoding and invalid input rejection'
} finally { Remove-Item -LiteralPath $root -Recurse -Force }
