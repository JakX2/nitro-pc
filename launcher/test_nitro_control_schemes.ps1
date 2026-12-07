# Windows PowerShell 5.1+, no game data or WinForms required.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'nitro_control_schemes.ps1')
. (Join-Path $PSScriptRoot 'nitro_custom_bindings.ps1')
. (Join-Path $PSScriptRoot 'nitro_custom_pad.ps1')
$launcher=Join-Path $PSScriptRoot 'nitro_launcher.ps1'
$root=Join-Path ([IO.Path]::GetTempPath()) ('nitro-schemes-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
function Assert-Equal($actual,$expected,[string]$message) {
    if ($actual -cne $expected) { throw "$message expected '$expected', got '$actual'" }
}
$originalEnvironment=@{}
foreach ($name in @('NITRO_PC_NITRO_DIRECT','NITRO_PC_NITRO_GESTURE','NITRO_PC_ART','NITRO_PC_CUSTOM_ART','NITRO_PC_PAD_MAP','NITRO_PC_MIXED','NITRO_PC_PAD_MAP_P1','NITRO_PC_PAD_MAP_P2','NITRO_PC_PAD_MAP_P3','NITRO_PC_PAD_MAP_P4')) { $originalEnvironment[$name]=[Environment]::GetEnvironmentVariable($name,'Process') }
try {
    foreach ($id in $script:nitroSchemes.Keys) {
        Assert-Equal (Get-NitroSchemeId $script:nitroSchemes[$id]) $id 'Label round trip'
        foreach ($profile in @('original','arrows','wasd','custom')) {
            $plan=Get-NitroInputPlan $id $profile
            $expectedInput='keyboard'; $expectedProfile='original'
            $expectedPc='0'; $expectedClassic='0'; $expectedNunchuk='0'; $expectedPrompts=''
            if ($id -cin @('xbox','ps4','pc_auto','pc_custom','pc_local')) { $expectedInput='pad'; $expectedPc='1' }
            elseif ($id -ceq 'wii_classic') { $expectedInput='pad'; $expectedClassic='1' }
            elseif ($id -ceq 'legacy_auto') { $expectedInput='auto' }
            elseif ($id -ceq 'wii_nunchuk') { $expectedProfile='arrows'; $expectedNunchuk='1' }
            elseif ($id -ceq 'pc_mixed') {
                $expectedProfile=if($profile -ceq 'original'){'arrows'}else{$profile}
                $expectedNunchuk='1';$expectedPc='1'
            }
            elseif ($id -ceq 'pc_detect') {
                $expectedProfile=if($profile -ceq 'original'){'arrows'}else{$profile}
                $expectedNunchuk='1'
                if($expectedProfile -cin @('arrows','wasd')){$expectedPrompts=$expectedProfile}
            }
            elseif ($id -ceq 'keyboard') {
                $expectedProfile=$profile
                if ($profile -cne 'original') { $expectedNunchuk='1' }
                if ($profile -cin @('arrows','wasd')) { $expectedPrompts=$profile }
            }
            Assert-Equal $plan.input $expectedInput "$id/$profile input"
            Assert-Equal $plan.profile $expectedProfile "$id/$profile profile"
            Assert-Equal $plan.pc_gamepad $expectedPc "$id/$profile PC pad"
            Assert-Equal $plan.wii_classic $expectedClassic "$id/$profile Classic"
            Assert-Equal $plan.nunchuk $expectedNunchuk "$id/$profile Nunchuk"
            Assert-Equal $plan.prompts $expectedPrompts "$id/$profile prompts"
        }
    }
    foreach ($case in @(@{profile='original'; note='keys.txt'}, @{profile='arrows'; note='Arrow keys drive'}, @{profile='wasd'; note='WASD drive'}, @{profile='custom'; note='saved bindings'})) {
        if (-not (Get-NitroSchemeNote 'keyboard' $case.profile).Contains($case.note)) { throw "Wrong keyboard note: $($case.profile)" }
    }
    function Test-DryRun([string]$ini,[string]$expectedId,[string]$expectedInput,[string]$expectedFlags,[string]$art='off',[string]$direct='0',[string]$note='',[string]$customArt='',[string]$padMap='',[string]$mixed='0',$playerMaps=@{}) {
        $path=Join-Path $root 'nitro_pc.ini'
        [IO.File]::WriteAllText($path,$ini,(New-Object Text.UTF8Encoding($false)))
        $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $launcher -Root $root -DryRun
        if ($LASTEXITCODE -ne 0) { throw "DryRun failed: $ini" }
        $text=$output -join [Environment]::NewLine
        if (-not $text.Contains("control_scheme=$expectedId ") -or -not $text.Contains("--input $expectedInput ") -or -not $text.Contains($expectedFlags)) {
            throw "Unexpected launch plan: $text"
        }
        if (-not $text.Contains("NITRO_PC_ART=$art NITRO_PC_NITRO_DIRECT=$direct NITRO_PC_NITRO_GESTURE=")) { throw "Unexpected artwork or gesture mode: $text" }
        if ($text.Contains('NITRO_PC_NITRO_GESTURE=up')) { throw 'Stale gesture override survived' }
        if ($note -and -not $text.Contains("Controls: $note")) { throw "Wrong control description: $text" }
        for($i=1;$i -le 4;$i++) { if ($output -cnotcontains "NITRO_PC_PAD_MAP_P$i=$($playerMaps[$i])") {throw "Wrong player map: $text"} }
        if ($output -cnotcontains "NITRO_PC_MIXED=$mixed") { throw "Wrong mixed mode: $text" }
        if ($output -cnotcontains "NITRO_PC_PAD_MAP=$padMap") { throw "Wrong pad map: $text" }
        if ($output -cnotcontains "NITRO_PC_CUSTOM_ART=$customArt") { throw "Wrong custom artwork payload: $text" }
        Assert-Equal ([IO.File]::ReadAllText($path)) $ini 'DryRun must not rewrite INI'
    }
    # Simulate stale diagnostic overrides inherited from a development terminal.
    $env:NITRO_PC_NITRO_DIRECT='0'
    $env:NITRO_PC_NITRO_GESTURE='up'
    $env:NITRO_PC_ART='ps4'
    $env:NITRO_PC_CUSTOM_ART='stale'
    $env:NITRO_PC_PAD_MAP='stale'
    $env:NITRO_PC_MIXED='1'
    foreach($i in 1..4){[Environment]::SetEnvironmentVariable("NITRO_PC_PAD_MAP_P$i",'stale','Process')}
    Test-DryRun "input = pad" 'pc_auto' 'pad' 'NITRO_PC_GAMEPAD=1 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0'
    Test-DryRun "input = auto" 'legacy_auto' 'auto' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0'
    Test-DryRun "input = keyboard" 'keyboard' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0'
    Test-DryRun ("input = pad"+[Environment]::NewLine+"control_scheme = ps4") 'ps4' 'pad' 'NITRO_PC_GAMEPAD=1 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0' 'ps4'
    Test-DryRun ("control_scheme = wii_classic"+[Environment]::NewLine+"input = pad") 'wii_classic' 'pad' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=1 NITRO_PC_NUNCHUK=0'
    Test-DryRun ("control_scheme = keyboard"+[Environment]::NewLine+"keyboard_profile = wasd") 'keyboard' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=wasd' 'keyboard' '1' 'WASD drive'
    Test-DryRun "control_scheme = wii_nunchuk" 'wii_nunchuk' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=' 'off' '1'
    Test-DryRun "control_scheme = xbox" 'xbox' 'pad' 'NITRO_PC_GAMEPAD=1 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0' 'xbox'
    Test-DryRun ("control_scheme = keyboard"+[Environment]::NewLine+"keyboard_profile = arrows") 'keyboard' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=arrows' 'keyboard' '1' 'Arrow keys drive'
    Test-DryRun ("control_scheme = keyboard"+[Environment]::NewLine+"keyboard_profile = custom") 'keyboard' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=' 'off' '1' 'Custom keyboard profile'
    if (-not (Get-NitroSchemeNote 'keyboard' 'arrows').Contains('WASD menu selection')) { throw 'Incorrect Arrows menu note' }
    if (-not (Get-NitroSchemeNote 'keyboard' 'wasd').Contains('arrow keys menu selection')) { throw 'Incorrect WASD menu note' }
    $arrow=Join-Path $PSScriptRoot 'nitro_keys_arrows.txt'
    $custom=Read-NitroBindings (Join-Path $PSScriptRoot 'nitro_keys_wasd.txt')
    $custom['A']='Return, Mouse Left, W'
    $custom['B']='Backspace, Mouse Right, S'
    $custom['Shake']='Left Shift, X'
    $custom['Z']='F'
    $custom['C']=''
    $custom['Up']='U'
    Save-NitroCustomKeys (Join-Path $root 'nitro_keys_custom.txt') $custom $arrow
    Test-DryRun ("control_scheme = keyboard"+[Environment]::NewLine+"keyboard_profile = custom") 'keyboard' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=custom' 'custom' '1' 'Custom keyboard profile' 'W|S|F|Left Shift|-|R|Tab|0'
    Test-DryRun "control_scheme = xbox" 'xbox' 'pad' 'NITRO_PC_GAMEPAD=1 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0' 'xbox'
    Test-DryRun "control_scheme = pc_custom" 'pc_custom' 'pad' 'NITRO_PC_GAMEPAD=1' 'xbox' '0' 'Custom controller' '' '1223456767|L'
    $padPath=Join-Path $root 'nitro_pad_custom.txt'
    Save-NitroPadConfig $padPath @{art='ps4';map='2123457667|R'}
    Test-DryRun "control_scheme = pc_custom" 'pc_custom' 'pad' 'NITRO_PC_GAMEPAD=1' 'ps4' '0' 'Custom controller' '' '2123457667|R'
    Test-DryRun "control_scheme = xbox" 'xbox' 'pad' 'NITRO_PC_GAMEPAD=1' 'xbox'
    $rejected=$false
    try { [void](Convert-NitroPadConfig 'xbox:0000000000|L') } catch { $rejected=$true }
    if (-not $rejected) { throw 'Incomplete custom mapping accepted' }
    $fixedPS4=Get-NitroPadEditorConfig $padPath 'ps4'
    $fixedXbox=Get-NitroPadEditorConfig $padPath 'xbox'
    $savedPad=Get-NitroPadEditorConfig $padPath 'pc_custom'
    if ($fixedPS4.art -cne 'ps4' -or $fixedPS4.map -cne '1223456767|L' -or
        $fixedXbox.art -cne 'xbox' -or $fixedXbox.map -cne '1223456767|L' -or
        $savedPad.art -cne 'ps4' -or $savedPad.map -cne '2123457667|R') { throw 'Incorrect custom pad editor starting profile' }
    foreach ($case in @(@{text='0|xbox';index=0;art='xbox'},@{text='7|ps4';index=7;art='ps4'},@{text='9|unknown';index=9;art='unknown'})) {
        $parsed=ConvertFrom-NitroPadCapture $case.text
        if ($parsed.index -ne $case.index -or $parsed.art -cne $case.art) { throw 'Controller capture output parsing failed' }
    }
    foreach ($bad in @('10|xbox','0|invalid','0|ps4|extra','-1|xbox','')) {
        $rejected=$false
        try { [void](ConvertFrom-NitroPadCapture $bad) } catch { $rejected=$true }
        if (-not $rejected) { throw 'Malformed controller capture accepted' }
    }
    $autoSettings=@{control_scheme='pc_detect';keyboard_profile='wasd';scale='2'}
    foreach($case in @(@{detected='none';scheme='keyboard'},@{detected='xbox';scheme='xbox'},@{detected='ps4';scheme='ps4'},@{detected='generic';scheme='pc_auto'})) {
        $resolved=Resolve-NitroStartupInput $autoSettings $case.detected
        Assert-Equal $resolved.control_scheme $case.scheme 'Automatic scheme resolution'
        Assert-Equal $resolved.keyboard_profile 'wasd' 'Fallback profile preserved'
        Assert-Equal $resolved.scale '2' 'Other settings preserved'
        Assert-Equal $autoSettings.control_scheme 'pc_detect' 'Saved automatic scheme preserved'
    }
    $originalFallback=Resolve-NitroStartupInput @{control_scheme='pc_detect';keyboard_profile='original'} 'none'
    Assert-Equal $originalFallback.keyboard_profile 'arrows' 'Automatic original fallback'
    $explicit=Resolve-NitroStartupInput @{control_scheme='ps4';keyboard_profile='original'} 'xbox'
    Assert-Equal $explicit.control_scheme 'ps4' 'Explicit scheme unaffected'
    foreach($case in @(@{text='none|0';scheme='none';count=0},@{text='xbox|1';scheme='xbox';count=1},@{text='ps4|2';scheme='ps4';count=2},@{text='generic|3';scheme='generic';count=3})) {
        $parsed=ConvertFrom-NitroPadDetection $case.text
        Assert-Equal $parsed.scheme $case.scheme 'Detection scheme'
        Assert-Equal $parsed.count $case.count 'Detection count'
    }
    foreach($bad in @('none|1','xbox|0','ps4|-1','generic|2|extra','unknown|1','')) {
        $rejected=$false
        try {[void](ConvertFrom-NitroPadDetection $bad)} catch {$rejected=$true}
        if(-not $rejected){throw 'Malformed detection accepted'}
    }
    Test-DryRun 'control_scheme = pc_detect' 'pc_detect' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=arrows' 'keyboard' '1' 'Automatic PC input'
    Test-DryRun ("control_scheme = pc_detect"+[Environment]::NewLine+"keyboard_profile = wasd") 'pc_detect' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=wasd' 'keyboard' '1' 'Automatic PC input'
    $defaultMap='1223456767|L'
    $p2Map='2123457667|R'
    Save-NitroPadConfig (Get-NitroPlayerPadPath $root 2) @{art='ps4';map=$p2Map}
    $mixedMaps=@{2=$p2Map;3=$defaultMap;4=$defaultMap}
    $localMaps=@{1=$defaultMap;2=$p2Map;3=$defaultMap;4=$defaultMap}
    Test-DryRun 'control_scheme = pc_mixed' 'pc_mixed' 'keyboard' 'NITRO_PC_GAMEPAD=1 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=' 'off' '1' 'Experimental:' '' '' '1' $mixedMaps
    Test-DryRun ("control_scheme = pc_mixed"+[Environment]::NewLine+"keyboard_profile = custom") 'pc_mixed' 'keyboard' 'NITRO_PC_GAMEPAD=1 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=' 'off' '1' 'Experimental:' '' '' '1' $mixedMaps
    Test-DryRun 'control_scheme = pc_local' 'pc_local' 'pad' 'NITRO_PC_GAMEPAD=1' 'off' '0' 'Local controller multiplayer' '' '' '0' $localMaps
    Test-DryRun 'control_scheme = xbox' 'xbox' 'pad' 'NITRO_PC_GAMEPAD=1' 'xbox'
    $badPath=Get-NitroPlayerPadPath $root 3
    [IO.File]::WriteAllText($badPath,'bad')
    $rejected=$false
    try {[void](Get-NitroPlayerPadMaps $root 'pc_local')} catch {$rejected=$true}
    if(-not $rejected){throw 'Invalid player map accepted'}
    if((Get-NitroPlayerPadMaps $root 'xbox').Count -ne 0){throw 'Fixed mode read multiplayer file'}
    # Technical settings remain compatible even though the normal UI
    # now puts them behind a separate Advanced dialog.
    $advancedIni=@('frames_ahead = 16','aid_guard = off','audio_buffer = 60','diagnostics = on','scale = 3','window = 1920x1080') -join [Environment]::NewLine
    $iniPath=Join-Path $root 'nitro_pc.ini'
    [IO.File]::WriteAllText($iniPath,$advancedIni,(New-Object Text.UTF8Encoding($false)))
    $out=& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $launcher -Root $root -DryRun
    if($LASTEXITCODE -ne 0){throw 'Advanced settings dry run failed'}
    $output=$out -join [Environment]::NewLine
    foreach($expected in @('--scale 3 --window 1920x1080','--frames-ahead 16','--watch 5','NITRO_AID_GUARD=0 NITRO_AUDIO_BUFFER_MS=60','WIIKIT_AUDIODBG=1 NITRO_QUEUE_DIAG=1')){
        if(-not $output.Contains($expected)){throw "Advanced setting lost: $expected"}
    }
    Assert-Equal ([IO.File]::ReadAllText($iniPath)) $advancedIni 'Advanced settings dry run must preserve INI'
    # A portable install uses its own executable, assets and symbols.
    # No actual binary, hardware, or retail data is needed for DryRun.
    $portableRoot=Join-Path $root 'Portable Nitro'
    [void][IO.Directory]::CreateDirectory($portableRoot)
    [IO.File]::WriteAllText((Join-Path $portableRoot 'nitro.exe'),'fixture')
    [IO.File]::WriteAllText((Join-Path $portableRoot 'nitro_pc.ini'),"control_scheme = keyboard`r`nkeyboard_profile = arrows")
    $out=& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $launcher -Root $portableRoot -DryRun
    if($LASTEXITCODE -ne 0){throw 'Portable dry run failed'}
    $output=$out -join [Environment]::NewLine
    foreach($expected in @("Executable: $(Join-Path $portableRoot 'nitro.exe')",('"' + (Join-Path $portableRoot 'game-data') + '"'),('"' + (Join-Path $portableRoot 'symbols.tsv') + '"'),'NITRO_PC_PROMPTS=arrows')){
        if(-not $output.Contains($expected)){throw "Wrong portable path: $expected"}
    }
    # Auto-discover the portable root when launching its own copied script.
    Copy-Item -LiteralPath $PSScriptRoot -Destination (Join-Path $portableRoot 'launcher') -Recurse
    $portableLauncher=Join-Path $portableRoot 'launcher\nitro_launcher.ps1'
    $out=& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $portableLauncher -DryRun
    if($LASTEXITCODE -ne 0 -or -not ($out -join [Environment]::NewLine).Contains("Executable: $(Join-Path $portableRoot 'nitro.exe')")) {
        throw 'Portable root autodetection failed'
    }
    Write-Host 'NITRO_SCHEMES_TEST passed plans, input profiles, advanced settings and portable launch paths'
} finally {
    foreach ($name in @('NITRO_PC_NITRO_DIRECT','NITRO_PC_NITRO_GESTURE','NITRO_PC_ART','NITRO_PC_CUSTOM_ART','NITRO_PC_PAD_MAP','NITRO_PC_MIXED','NITRO_PC_PAD_MAP_P1','NITRO_PC_PAD_MAP_P2','NITRO_PC_PAD_MAP_P3','NITRO_PC_PAD_MAP_P4')) { [Environment]::SetEnvironmentVariable($name,$originalEnvironment[$name],'Process') }
    Remove-Item -LiteralPath $root -Recurse -Force
}
