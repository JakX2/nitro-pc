# Windows PowerShell 5.1 / WinForms. Adapted from the project's Undercover launcher.
# Source: research/wiicompiled-undercover, research/wiicompiled_undercover/undercover_launcher.ps1
# Original blob: fdc9e90ece79e8785dec78e4deccf25ba31c0cd2
param([string]$Root = 'C:\Nitro', [string]$RuntimeBin = 'C:\msys64\clang64\bin',
    [switch]$DryRun, [switch]$PlayNow, [switch]$ImportData)
$ErrorActionPreference = 'Stop'
# Direct launch has no visible PowerShell console. Report initialization
# errors (including malformed INI files) before the PlayNow branch too.
trap {
    if ($PlayNow -or $ImportData) {
        Add-Type -AssemblyName System.Windows.Forms
        [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Nitro startup error')
        exit 1
    }
    break
}
if (([int][bool]$DryRun + [int][bool]$PlayNow + [int][bool]$ImportData) -gt 1) {throw 'Choose one of DryRun, PlayNow or ImportData.'}
# A copied launcher beside a packaged executable automatically uses
# its own directory, without changing the existing developer layout.
$scriptRoot=Split-Path -Parent $PSScriptRoot
if (-not $PSBoundParameters.ContainsKey('Root') -and [IO.File]::Exists((Join-Path $scriptRoot 'nitro.exe'))) {
    $Root=$scriptRoot
}
$Root = [IO.Path]::GetFullPath($Root)
if (-not [IO.Directory]::Exists($Root)) { throw "Missing Nitro root: $Root" }
$config = Join-Path $Root 'nitro_pc.ini'
$portable=[IO.File]::Exists((Join-Path $Root 'nitro.exe'))
if ($portable) {
    $exe=Join-Path $Root 'nitro.exe'
    $disc=Join-Path $Root 'game-data'
    $symbols=Join-Path $Root 'symbols.tsv'
    if (-not $PSBoundParameters.ContainsKey('RuntimeBin')) {$RuntimeBin=''}
} else {
    $exe = Join-Path $Root 'build-release\build\nitro.exe'
    $disc = Join-Path $Root 'nitro unpacked'
    $symbols = Join-Path $Root 'build-release\generated\symbols.tsv'
}
$keys = Join-Path $Root 'keys.txt'
$customKeys = Join-Path $Root 'nitro_keys_custom.txt'
$customPad = Join-Path $Root 'nitro_pad_custom.txt'
. (Join-Path $PSScriptRoot 'nitro_custom_pad.ps1')
$profileArrows = Join-Path $PSScriptRoot 'nitro_keys_arrows.txt'
$profileWasd = Join-Path $PSScriptRoot 'nitro_keys_wasd.txt'
. (Join-Path $PSScriptRoot 'nitro_custom_bindings.ps1')
. (Join-Path $PSScriptRoot 'nitro_control_schemes.ps1')
. (Join-Path $PSScriptRoot 'nitro_data_import.ps1')
$profileWiiClassic = Join-Path $PSScriptRoot 'nitro_keys_wii_classic.txt'
$nand = Join-Path $Root 'nand'
$defaults = [ordered]@{
    window='1280x720'; fullscreen='off'; scale='1'; aspect='console'
    frames_ahead='256'; control_scheme='keyboard'; keyboard_profile='original'; audio='on'; aid_guard='on'
    audio_buffer='20'; diagnostics='off'
}
# First-run portable installations use the tested PC arrow preset.
if ($portable) { $defaults.keyboard_profile='arrows' }
$allowed = @{
    window=@('854x480','1280x720','1600x900','1920x1080','2560x1440','3840x2160')
    fullscreen=@('off','on'); scale=@('1','2','3','4'); aspect=@('console','16:9','4:3')
    frames_ahead=@('4','16','32','64','128','256'); control_scheme=@($script:nitroSchemes.Keys)
    keyboard_profile=@('original','arrows','wasd','custom')
    audio=@('on','off'); aid_guard=@('on','off'); audio_buffer=@('20','40','60','80')
    diagnostics=@('off','on')
}
$values = @{}
foreach ($key in $defaults.Keys) { $values[$key] = $defaults[$key] }
if ([IO.File]::Exists($config)) {
    $seen = @{}
    foreach ($line in [IO.File]::ReadAllLines($config)) {
        if ($line -match '^\s*(?:[#;].*)?$') { continue }
        if ($line -notmatch '^\s*([^#;=\s]+)\s*=\s*(.*?)\s*$') { throw "Malformed setting in $config" }
        $key = $Matches[1]; $value = $Matches[2]
        if ($seen.ContainsKey($key)) { throw "Duplicate INI setting: $key" }
        if ($key -ceq 'input') {
            # Validate the legacy value even if an explicit scheme is present.
            $legacyScheme = Convert-NitroLegacyInput $value
            $seen[$key] = $true
            continue
        }
        if ($key -cnotin $defaults.Keys -or $value -cnotin $allowed[$key]) { throw "Unknown or invalid setting: $key = $value" }
        $seen[$key] = $true; $values[$key] = $value
    }
    if ($seen.ContainsKey('input') -and -not $seen.ContainsKey('control_scheme')) {
        $values.control_scheme = $legacyScheme
    }
}
function Save-Config($settings) {
    $output = @('# Nitro PC launcher settings. Applied at startup.')
    foreach ($key in $defaults.Keys) {
        if ($settings[$key] -cnotin $allowed[$key]) { throw "Invalid setting: $key" }
        $output += "$key = $($settings[$key])"
    }
    $tmp = "$config.$([Guid]::NewGuid().ToString('N')).tmp"
    try {
        [IO.File]::WriteAllLines($tmp,[string[]]$output,(New-Object Text.UTF8Encoding($false)))
        if ([IO.File]::Exists($config)) { [IO.File]::Replace($tmp,$config,"$config.launcher.bak") }
        else { [IO.File]::Move($tmp,$config) }
    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
}
function Get-KeyboardPath($settings) {
    if ($settings.control_scheme -ceq 'wii_classic') { return $profileWiiClassic }
    $plan = Get-NitroInputPlan $settings.control_scheme $settings.keyboard_profile
    switch -CaseSensitive ($plan.profile) {
        'arrows' { return $profileArrows }
        'wasd' { return $profileWasd }
        'custom' { return $customKeys }
        default { return $keys }
    }
}
function Get-LaunchArguments($settings) {
    $activeKeys = Get-KeyboardPath $settings
    $plan = Get-NitroInputPlan $settings.control_scheme $settings.keyboard_profile
    # All paths are fixed Windows paths; no shell evaluation or arbitrary command strings.
    $arguments = @(('"' + $disc + '"'),'--symbols',('"' + $symbols + '"'),'--nand',('"' + $nand + '"'),'--keys',('"' + $activeKeys + '"'),
        '--scale',$settings.scale,'--window',$settings.window,'--input',$plan.input,
        '--frames-ahead',$settings.frames_ahead)
    if ($settings.fullscreen -ceq 'on') { $arguments += '--fullscreen' }
    if ($settings.aspect -cne 'console') { $arguments += @('--aspect',$settings.aspect) }
    if ($settings.audio -ceq 'off') { $arguments += '--no-audio' }
    if ($settings.diagnostics -ceq 'on') { $arguments += @('--watch','5') }
    return ($arguments -join ' ')
}
function Set-LaunchEnvironment($settings) {
    $env:NITRO_CP_FIRST = '1'
    $env:WIIKIT_STRICT_DISC = '1'
    $env:NITRO_SKIP_WII_STARTUP = '1'
    $env:NITRO_WII_HOME_MENU = '0'
    $env:NITRO_AID_GUARD = if ($settings.aid_guard -ceq 'on') { '1' } else { '0' }
    $env:NITRO_AUDIO_BUFFER_MS = $settings.audio_buffer
    $plan = Get-NitroInputPlan $settings.control_scheme $settings.keyboard_profile
    $env:NITRO_PC_NUNCHUK = $plan.nunchuk
    # The launcher selects the normal tested gesture, regardless of research-shell overrides.
    $env:NITRO_PC_NITRO_DIRECT = $plan.nunchuk
    [Environment]::SetEnvironmentVariable('NITRO_PC_NITRO_GESTURE',$null,'Process')
    $env:NITRO_PC_GAMEPAD = $plan.pc_gamepad
    $env:NITRO_PC_MIXED = if ($settings.control_scheme -ceq 'pc_mixed') {'1'} else {'0'}
    $env:NITRO_WII_CLASSIC = $plan.wii_classic
    [Environment]::SetEnvironmentVariable('NITRO_PC_PROMPTS',$null,'Process')
    if ($plan.prompts) { $env:NITRO_PC_PROMPTS = $plan.prompts }
    # Explicit PC artwork selection, no override for generic or original Wii devices.
    $env:NITRO_PC_ART = 'off'
    [Environment]::SetEnvironmentVariable('NITRO_PC_PAD_MAP',$null,'Process')
    $playerMaps=Get-NitroPlayerPadMaps $Root $settings.control_scheme
    for($i=1;$i -le 4;$i++) {
        [Environment]::SetEnvironmentVariable("NITRO_PC_PAD_MAP_P$i",$playerMaps[$i],'Process')
    }
    [Environment]::SetEnvironmentVariable('NITRO_PC_CUSTOM_ART',$null,'Process')
    if ($settings.control_scheme -ceq 'pc_custom') {
        $padConfig=Read-NitroPadConfig $customPad
        $env:NITRO_PC_PAD_MAP=$padConfig.map
        $env:NITRO_PC_ART=$padConfig.art
    }
    elseif ($settings.control_scheme -cin @('xbox','ps4')) { $env:NITRO_PC_ART = $settings.control_scheme }
    elseif ($settings.control_scheme -ceq 'keyboard' -and $plan.prompts) { $env:NITRO_PC_ART = 'keyboard' }
    elseif ($settings.control_scheme -ceq 'keyboard' -and $plan.profile -ceq 'custom' -and [IO.File]::Exists($customKeys)) {
        $env:NITRO_PC_CUSTOM_ART = Get-NitroCustomArtwork (Read-NitroBindings $customKeys) ([IO.File]::ReadAllLines($profileArrows))
        $env:NITRO_PC_PROMPTS = 'custom'
        $env:NITRO_PC_ART = 'custom'
    }
    foreach ($name in @('WIIKIT_DISCLOG','WIIKIT_AUDIODBG','NITRO_QUEUE_DIAG','NITRO_DISC_WAIT_SECONDS','WIIKIT_PROFILE')) {
        [Environment]::SetEnvironmentVariable($name,$null,'Process')
    }
    if ($settings.diagnostics -ceq 'on') {
        $env:WIIKIT_AUDIODBG = '1'; $env:NITRO_QUEUE_DIAG = '1'
    }
}
function Start-Nitro($settings) {
    $savedSettings=$settings
    if ($portable) {
        # The modal importer is invoked only on Play, never in DryRun.
        if (-not (Confirm-NitroGameData $form $disc)) {return $null}
    }
    foreach ($path in @($exe,$symbols,(Join-Path $disc 'sys\main.dol'),(Join-Path $disc 'sys\fst.bin'),(Join-Path $disc 'sys\boot.bin'),(Join-Path $disc 'sys\bi2.bin'),(Join-Path $disc 'sys\apploader.img'),(Join-Path $disc 'ticket.bin'),(Join-Path $disc 'tmd.bin'))) {
        if (-not [IO.File]::Exists($path)) { throw "Missing required file: $path" }
    }
    if (-not [IO.Directory]::Exists((Join-Path $disc 'files'))) { throw 'Missing extracted files directory' }
    if ($settings.control_scheme -ceq 'pc_detect') {
        $helper=Join-Path ([IO.Path]::GetDirectoryName($exe)) 'nitro-pad-capture.exe'
        $detected=Get-NitroDetectedPad $helper $RuntimeBin
        $settings=Resolve-NitroStartupInput $settings $detected.scheme
        Write-Host "Detected $($detected.count) SDL controller(s); effective scheme=$($settings.control_scheme)"
    }
    $plan = Get-NitroInputPlan $settings.control_scheme $settings.keyboard_profile
    if ($settings.control_scheme -ceq 'wii_classic' -and -not [IO.File]::Exists($profileWiiClassic)) { throw 'Missing original Classic Controller configuration. Restore the launcher files.' }
    if ($plan.profile -cne 'original') {
        $path = Get-KeyboardPath $settings
        if (-not [IO.File]::Exists($path)) { throw "Missing keyboard profile: $path. Use Edit key bindings to create a custom profile." }
        $map = Read-NitroBindings $path
        [void]@(ConvertTo-NitroCustomKeys $map ([IO.File]::ReadAllLines($profileArrows)))
        # Fixed presets must match their prompt text. A user-edited preset belongs in custom.
        $expected = @{
            arrows='f59133c87b0d8fb591886afd95b92e321681e01fd0ab62927ab48327be7f2b1f'
            wasd='b5af3a75fe3f577ae9d300857199c96a6d445bea5d43c999fd17fc8e169862a3'
        }
        if ($expected.ContainsKey($plan.profile)) {
            $normalized = [IO.File]::ReadAllText($path).Replace("`r`n","`n")
            $sha = [Security.Cryptography.SHA256]::Create()
            try { $digest = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($normalized))).Replace('-','').ToLowerInvariant() }
            finally { $sha.Dispose() }
            if ($digest -cne $expected[$plan.profile]) { throw 'The preset was modified. Restore the shipped file or use the custom profile to avoid incorrect in-game prompts.' }
        }
    }
    Set-LaunchEnvironment $settings
    Save-Config $savedSettings
    if ($RuntimeBin -and [IO.Directory]::Exists($RuntimeBin)) { $env:PATH = "$RuntimeBin;$env:PATH" }
    $logDir = Join-Path $Root 'logs'
    [void][IO.Directory]::CreateDirectory($logDir)
    $prefix = Join-Path $logDir ("nitro-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + "-" + [Guid]::NewGuid().ToString('N').Substring(0,8))
    # Keep the launcher alive during play so PowerShell can finish both redirected streams.
    $process = Start-Process -FilePath $exe -ArgumentList (Get-LaunchArguments $settings) -WorkingDirectory $Root -RedirectStandardOutput "$prefix.stdout.log" -RedirectStandardError "$prefix.stderr.log" -PassThru
    Write-Host "Nitro PID $($process.Id). Logs: $prefix.*.log"
    return $process
}
if ($DryRun) {
    # DryRun never touches hardware or starts a process; show no-pad fallback.
    $effective=Resolve-NitroStartupInput $values 'none'
    Set-LaunchEnvironment $effective
    Write-Output ('Executable: ' + $exe)
    Write-Output ('Arguments: ' + (Get-LaunchArguments $effective))
    Write-Output "NITRO_CP_FIRST=$env:NITRO_CP_FIRST WIIKIT_STRICT_DISC=$env:WIIKIT_STRICT_DISC NITRO_AID_GUARD=$env:NITRO_AID_GUARD NITRO_AUDIO_BUFFER_MS=$env:NITRO_AUDIO_BUFFER_MS"
    Write-Output "WIIKIT_AUDIODBG=$env:WIIKIT_AUDIODBG NITRO_QUEUE_DIAG=$env:NITRO_QUEUE_DIAG"
    Write-Output "control_scheme=$($values.control_scheme) NITRO_PC_GAMEPAD=$env:NITRO_PC_GAMEPAD NITRO_WII_CLASSIC=$env:NITRO_WII_CLASSIC NITRO_PC_NUNCHUK=$env:NITRO_PC_NUNCHUK NITRO_PC_PROMPTS=$env:NITRO_PC_PROMPTS"
    Write-Output "NITRO_PC_ART=$env:NITRO_PC_ART NITRO_PC_NITRO_DIRECT=$env:NITRO_PC_NITRO_DIRECT NITRO_PC_NITRO_GESTURE=$env:NITRO_PC_NITRO_GESTURE"
    Write-Output "effective_scheme=$($effective.control_scheme) effective_keyboard_profile=$($effective.keyboard_profile)"
    Write-Output "NITRO_PC_CUSTOM_ART=$env:NITRO_PC_CUSTOM_ART"
    Write-Output "NITRO_PC_PAD_MAP=$env:NITRO_PC_PAD_MAP"
    Write-Output "NITRO_PC_MIXED=$env:NITRO_PC_MIXED"
    for($i=1;$i -le 4;$i++) { Write-Output ("NITRO_PC_PAD_MAP_P$i="+[Environment]::GetEnvironmentVariable("NITRO_PC_PAD_MAP_P$i",'Process')) }
    Write-Output ('Controls: ' + (Get-NitroSchemeNote $values.control_scheme $values.keyboard_profile))
    exit 0
}

if ($ImportData) {
    Add-Type -AssemblyName System.Windows.Forms
    try {
        if (-not $portable) {throw 'The game-data importer is for an installed portable build.'}
        [void](Confirm-NitroGameData $null $disc)
        exit 0
    } catch {
        [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Nitro game data')
        exit 1
    }
}
if ($PlayNow) {
    Add-Type -AssemblyName System.Windows.Forms
    try {
        $directProcess=Start-Nitro $values
        if ($null -eq $directProcess) {exit 0}
        try {
            $directProcess.WaitForExit()
            $exitCode=$directProcess.ExitCode
        } finally {$directProcess.Dispose()}
        if ($exitCode -ne 0) {
            [void][Windows.Forms.MessageBox]::Show("Nitro exited with code $exitCode. See the logs folder under $Root.",'Nitro')
        }
        exit $exitCode
    } catch {
        [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Nitro startup error')
        exit 1
    }
}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$form = New-Object Windows.Forms.Form
$form.Text = 'Need for Speed Nitro - PC launcher'
$iconPath = Join-Path $Root 'nfsnitro.ico'
if ([IO.File]::Exists($iconPath)) {
    try { $form.Icon = New-Object Drawing.Icon($iconPath) } catch { Write-Warning 'Launcher icon could not be loaded.' }
}
$clientHeight = [Math]::Min(552, [Math]::Max(300, [Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height - 80))
$form.ClientSize = New-Object Drawing.Size(520,$clientHeight)
$form.AutoScroll = $true
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.StartPosition = 'CenterScreen'
$controls = @{}
# Like Undercover, presets are shortcuts. Only options implemented by Nitro are exposed.
function Get-GraphicsPreset([string]$name) {
    switch -CaseSensitive ($name) {
        'Original' { return @{scale='1'} }
        'Performance' { return @{scale='2'} }
        'High Quality' { return @{scale='4'} }
        'Custom' { return @{} }
        default { throw 'Unknown graphics preset' }
    }
}
function Get-CurrentGraphicsPreset($settings) {
    foreach ($name in @('Original','Performance','High Quality')) {
        $preset = Get-GraphicsPreset $name
        $matchesPreset = $true
        foreach ($key in $preset.Keys) {
            if ([string]$settings[$key].SelectedItem -cne $preset[$key]) { $matchesPreset = $false; break }
        }
        if ($matchesPreset) { return $name }
    }
    return 'Custom'
}
function Set-GraphicsPreset($settings,[string]$name) {
    $preset = Get-GraphicsPreset $name
    # Validate the full selection before mutating controls.
    foreach ($key in $preset.Keys) {
        if (-not $settings.ContainsKey($key) -or -not $settings[$key].Items.Contains($preset[$key])) {
            throw "Preset option unavailable: $key"
        }
    }
    foreach ($key in $preset.Keys) { $settings[$key].SelectedItem = $preset[$key] }
}

function Add-Choice($key,$label,$choices,$fallback,$y) {
    $y += 37 # reserve the first row for the graphics preset shortcut
    $l = New-Object Windows.Forms.Label
    $l.Text = $label
    $l.Location = New-Object Drawing.Point(18,($y+4))
    $l.Size = New-Object Drawing.Size(230,24)
    $form.Controls.Add($l)
    $c = New-Object Windows.Forms.ComboBox
    $c.Location = New-Object Drawing.Point(250,$y)
    $c.Size = New-Object Drawing.Size(246,24)
    $c.DropDownStyle = 'DropDownList'
    # Format the visible text only. SelectedItem remains the original CLI/INI value.
    if ($key -ceq 'scale') {
        $c.FormattingEnabled = $true
        $c.DropDownWidth = 300
        $c.Add_Format({
            param($sender,$eventArgs)
            $eventArgs.Value = switch -CaseSensitive ([string]$eventArgs.ListItem) {
                '1' { '1x - 640x528 (480p class)' }
                '2' { '2x - 1280x1056 (~1080p height)' }
                '3' { '3x - 1920x1584 (1584p)' }
                '4' { '4x - 2560x2112 (~2160p height)' }
                default { [string]$eventArgs.ListItem }
            }
        })
    } elseif ($key -ceq 'window') {
        $c.FormattingEnabled = $true
        $c.Add_Format({
            param($sender,$eventArgs)
            $eventArgs.Value = switch -CaseSensitive ([string]$eventArgs.ListItem) {
                '854x480' { '480p - 854x480' }
                '1280x720' { '720p - 1280x720' }
                '1600x900' { '900p - 1600x900' }
                '1920x1080' { '1080p - 1920x1080' }
                '2560x1440' { '1440p - 2560x1440' }
                '3840x2160' { '2160p / 4K - 3840x2160' }
                default { [string]$eventArgs.ListItem }
            }
        })
    }
    foreach ($v in $choices) { [void]$c.Items.Add($v) }
    $current = if ($values.ContainsKey($key)) { [string]$values[$key] } else { $fallback }
    if ($key -ceq 'control_scheme') { $current = $script:nitroSchemes[$current] }
    $c.SelectedItem = $current
    $form.Controls.Add($c)
    $controls[$key] = $c
}
Add-Choice 'window' 'Output / window resolution' $allowed.window $defaults.window 18
Add-Choice 'fullscreen' 'Fullscreen' $allowed.fullscreen $defaults.fullscreen 55
Add-Choice 'scale' 'Internal rendering resolution' $allowed.scale $defaults.scale 92
Add-Choice 'aspect' 'Console aspect setting' $allowed.aspect $defaults.aspect 129
Add-Choice 'control_scheme' 'Control scheme' @($script:nitroSchemes.Values) $defaults.control_scheme 166
Add-Choice 'keyboard_profile' 'Keyboard profile' $allowed.keyboard_profile $defaults.keyboard_profile 203
Add-Choice 'audio' 'Audio output' $allowed.audio $defaults.audio 240
# Advanced settings keep their saved values and existing CLI semantics.
$advancedKeys=@('frames_ahead','aid_guard','audio_buffer','diagnostics')
$advancedValues=@{}
foreach($key in $advancedKeys) { $advancedValues[$key]=$values[$key] }
function Edit-AdvancedSettings {
    $dialog=New-Object Windows.Forms.Form
    $dialog.Text='Nitro - advanced settings'
    $dialog.StartPosition='CenterParent'
    $dialog.FormBorderStyle='FixedDialog'
    $dialog.MaximizeBox=$false
    $dialog.MinimizeBox=$false
    $dialog.ClientSize=New-Object Drawing.Size(480,360)
    $dialog.AutoScroll=$true
    $intro=New-Object Windows.Forms.Label
    $intro.Text='These runtime and troubleshooting settings are normally best left at their defaults.'
    $intro.Location=New-Object Drawing.Point(16,12)
    $intro.Size=New-Object Drawing.Size(440,38)
    $dialog.Controls.Add($intro)
    $fields=@{}
    $rows=@(
        @{key='frames_ahead';label='Frame queue limit';hint='Experimental. Default 256; not a measured latency.'},
        @{key='aid_guard';label='Audio timing guard';hint='Default on. Requires the experimental audio build.'},
        @{key='audio_buffer';label='Audio buffer (ms)';hint='Default 20. Requires the experimental audio build.'},
        @{key='diagnostics';label='Detailed diagnostics';hint='Default off. Enables verbose troubleshooting logs.'}
    )
    $y=54
    foreach($row in $rows) {
        $key=$row.key
        $label=New-Object Windows.Forms.Label
        $label.Text=$row.label
        $label.Location=New-Object Drawing.Point(16,($y+4))
        $label.Size=New-Object Drawing.Size(250,24)
        $dialog.Controls.Add($label)
        $choice=New-Object Windows.Forms.ComboBox
        $choice.DropDownStyle='DropDownList'
        $choice.Location=New-Object Drawing.Point(300,$y)
        $choice.Size=New-Object Drawing.Size(160,24)
        foreach($item in $allowed[$key]) { [void]$choice.Items.Add($item) }
        $choice.SelectedItem=[string]$advancedValues[$key]
        $fields[$key]=$choice
        $dialog.Controls.Add($choice)
        $hint=New-Object Windows.Forms.Label
        $hint.Text=$row.hint
        $hint.Location=New-Object Drawing.Point(16,($y+28))
        $hint.Size=New-Object Drawing.Size(440,24)
        $dialog.Controls.Add($hint)
        $y+=60
    }
    $restore=New-Object Windows.Forms.Button
    $restore.Text='Restore defaults'
    $restore.Location=New-Object Drawing.Point(16,312)
    $restore.Size=New-Object Drawing.Size(140,32)
    $restore.Tag=$fields
    $restore.Add_Click({param($sender,$eventArgs)
        foreach($key in $sender.Tag.Keys) {$sender.Tag[$key].SelectedItem=$defaults[$key]}
    })
    $dialog.Controls.Add($restore)
    $ok=New-Object Windows.Forms.Button
    $ok.Text='OK'
    $ok.Location=New-Object Drawing.Point(280,312)
    $ok.Size=New-Object Drawing.Size(85,32)
    $ok.DialogResult=[Windows.Forms.DialogResult]::OK
    $dialog.Controls.Add($ok)
    $cancel=New-Object Windows.Forms.Button
    $cancel.Text='Cancel'
    $cancel.Location=New-Object Drawing.Point(375,312)
    $cancel.Size=New-Object Drawing.Size(85,32)
    $cancel.DialogResult=[Windows.Forms.DialogResult]::Cancel
    $dialog.Controls.Add($cancel)
    $dialog.AcceptButton=$ok
    $dialog.CancelButton=$cancel
    try {
        if($dialog.ShowDialog($form) -eq [Windows.Forms.DialogResult]::OK) {
            foreach($key in $advancedKeys) {$advancedValues[$key]=[string]$fields[$key].SelectedItem}
        }
    } finally {$dialog.Dispose()}
}
$controls['keyboard_profile'].Enabled = ((Get-NitroSchemeId ([string]$controls['control_scheme'].SelectedItem)) -cin @('keyboard','pc_detect','pc_mixed'))
$presetLabel = New-Object Windows.Forms.Label
$presetLabel.Text = 'Graphics preset'
$presetLabel.Location = New-Object Drawing.Point(18,22)
$presetLabel.Size = New-Object Drawing.Size(230,24)
$form.Controls.Add($presetLabel)
$graphicsPreset = New-Object Windows.Forms.ComboBox
$graphicsPreset.Location = New-Object Drawing.Point(250,18)
$graphicsPreset.Size = New-Object Drawing.Size(246,24)
$graphicsPreset.DropDownStyle = 'DropDownList'
foreach ($name in @('Original','Performance','High Quality','Custom')) { [void]$graphicsPreset.Items.Add($name) }
$graphicsPreset.SelectedItem = Get-CurrentGraphicsPreset $controls
$graphicsPreset.Add_SelectionChangeCommitted({
    try { Set-GraphicsPreset $controls ([string]$graphicsPreset.SelectedItem) }
    catch {
        [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Graphics preset')
        $graphicsPreset.SelectedItem = Get-CurrentGraphicsPreset $controls
    }
})
foreach ($key in (Get-GraphicsPreset 'High Quality').Keys) {
    $controls[$key].Add_SelectionChangeCommitted({ $graphicsPreset.SelectedItem = Get-CurrentGraphicsPreset $controls })
}
$form.Controls.Add($graphicsPreset)

$note = New-Object Windows.Forms.Label
function Update-InputNote {
    $id = Get-NitroSchemeId ([string]$controls['control_scheme'].SelectedItem)
    $note.Text = Get-NitroSchemeNote $id ([string]$controls['keyboard_profile'].SelectedItem)
    $controls['keyboard_profile'].Enabled = ($id -cin @('keyboard','pc_detect','pc_mixed'))
    if ($null -ne $playerEdit) { $playerEdit.Enabled=($id -cin @('pc_mixed','pc_local')) }
    if ($null -ne $edit) {
        $edit.Enabled = ($id -cin @('keyboard','pc_detect','pc_mixed','pc_custom','xbox','ps4','pc_auto'))
        $edit.Text = if ($id -cin @('keyboard','pc_detect','pc_mixed')) {'Edit key bindings'} else {'Edit pad bindings'}
    }
}
Update-InputNote
$controls['control_scheme'].Add_SelectedIndexChanged({ Update-InputNote })
$controls['keyboard_profile'].Add_SelectedIndexChanged({ Update-InputNote })
$note.Location = New-Object Drawing.Point(18,324)
$note.Size = New-Object Drawing.Size(480,86)
$form.Controls.Add($note)
function Get-Settings {
    $settings = @{}
    foreach ($key in $controls.Keys) {
        $value = [string]$controls[$key].SelectedItem
        if ($key -ceq 'control_scheme') { $value = Get-NitroSchemeId $value }
        if ($value -cnotin $allowed[$key]) { throw "Invalid setting: $key" }
        $settings[$key] = $value
    }
    foreach($key in $advancedKeys) {
        $value=[string]$advancedValues[$key]
        if($value -cnotin $allowed[$key]) {throw "Invalid advanced setting: $key"}
        $settings[$key]=$value
    }
    return $settings
}
$edit = New-Object Windows.Forms.Button
$edit.Text = 'Edit key bindings'
$edit.Location = New-Object Drawing.Point(18,414)
$edit.Size = New-Object Drawing.Size(154,34)
$edit.Add_Click({
    try {
        $id=Get-NitroSchemeId ([string]$controls['control_scheme'].SelectedItem)
        if ($id -cin @('pc_custom','xbox','ps4','pc_auto')) {
            if ($null -ne $script:gameProcess -and -not $script:gameProcess.HasExited) {
                throw 'Close Nitro before capturing controller inputs.'
            }
            $captureHelper=Join-Path ([IO.Path]::GetDirectoryName($exe)) 'nitro-pad-capture.exe'
            if (Edit-NitroPadConfig $form $customPad $id $captureHelper $RuntimeBin) { $controls['control_scheme'].SelectedItem=$script:nitroSchemes['pc_custom'] }
            return
        }
        $profile = [string]$controls['keyboard_profile'].SelectedItem
        if ($id -cin @('pc_detect','pc_mixed') -and $profile -ceq 'original') { $profile='arrows' }
        if ($profile -ceq 'original') {
            if (-not [IO.File]::Exists($keys)) {
                [void][Windows.Forms.MessageBox]::Show('Launch Nitro once to generate the original WiiKit keys.txt. Then use this button to edit it.','Nitro controls')
            } else { Start-Process notepad.exe -ArgumentList ('"'+$keys+'"') }
        } else {
            if (Edit-NitroCustomKeys $form $customKeys $profileArrows $profileWasd $profile) {
                $controls['keyboard_profile'].SelectedItem = 'custom'
            }
        }
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Launcher error') }
})
$form.Controls.Add($edit)
$playerEdit=New-Object Windows.Forms.Button
$playerEdit.Text='Player pad bindings'
$playerEdit.Location=New-Object Drawing.Point(18,496)
$playerEdit.Size=New-Object Drawing.Size(205,40)
$playerEdit.Add_Click({
    try {
        if ($null -ne $script:gameProcess -and -not $script:gameProcess.HasExited) {throw 'Close Nitro before editing player bindings.'}
        $id=Get-NitroSchemeId ([string]$controls['control_scheme'].SelectedItem)
        if ($id -cnotin @('pc_mixed','pc_local')) {return}
        $helper=Join-Path ([IO.Path]::GetDirectoryName($exe)) 'nitro-pad-capture.exe'
        Edit-NitroPlayerPad $form $Root $id $helper $RuntimeBin
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Player bindings') }
})
$form.Controls.Add($playerEdit)
Update-InputNote
$logs = New-Object Windows.Forms.Button
$logs.Text = 'Open logs'
$logs.Location = New-Object Drawing.Point(184,414)
$logs.Size = New-Object Drawing.Size(112,34)
$logs.Add_Click({
    try {
        $dir = Join-Path $Root 'logs'
        [void][IO.Directory]::CreateDirectory($dir)
        Start-Process explorer.exe -ArgumentList ('"'+$dir+'"')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Launcher error') }
})
$form.Controls.Add($logs)
$reset = New-Object Windows.Forms.Button
$reset.Text = 'Reset defaults'
$reset.Location = New-Object Drawing.Point(307,414)
$reset.Size = New-Object Drawing.Size(190,34)
$reset.Add_Click({
    foreach ($key in $controls.Keys) {
        $controls[$key].SelectedItem = if ($key -ceq 'control_scheme') { $script:nitroSchemes[$defaults[$key]] } else { $defaults[$key] }
    }
    foreach($key in $advancedKeys) {$advancedValues[$key]=$defaults[$key]}
    $graphicsPreset.SelectedItem = Get-CurrentGraphicsPreset $controls
})
$form.Controls.Add($reset)
$advanced=New-Object Windows.Forms.Button
$advanced.Text='Advanced settings...'
$advanced.Location=New-Object Drawing.Point(18,454)
$advanced.Size=New-Object Drawing.Size(479,32)
if($portable) {$advanced.Size=New-Object Drawing.Size(230,32)}
$advanced.Add_Click({
    try {Edit-AdvancedSettings} catch {[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Advanced settings')}
})
$form.Controls.Add($advanced)
if($portable) {
    $importButton=New-Object Windows.Forms.Button
    $importButton.Text='Import game data...'
    $importButton.Location=New-Object Drawing.Point(260,454)
    $importButton.Size=New-Object Drawing.Size(237,32)
    $importButton.Add_Click({
        try {
            if ($null -ne $script:gameProcess -and -not $script:gameProcess.HasExited) {throw 'Close Nitro before importing game data.'}
            [void](Confirm-NitroGameData $form $disc)
        } catch {[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Nitro game data')}
    })
    $form.Controls.Add($importButton)
}
$save = New-Object Windows.Forms.Button
$save.Text = 'Save settings'
$save.Location = New-Object Drawing.Point(235,496)
$save.Size = New-Object Drawing.Size(125,40)
$save.Add_Click({ try { Save-Config (Get-Settings); [void][Windows.Forms.MessageBox]::Show('Settings saved.','Nitro') } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Launcher error') } })
$form.Controls.Add($save)
$play = New-Object Windows.Forms.Button
$play.Text = 'Play'
$play.Location = New-Object Drawing.Point(372,496)
$play.Size = New-Object Drawing.Size(125,40)
$script:gameProcess = $null
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 500
$timer.Add_Tick({
    if ($null -eq $script:gameProcess -or -not $script:gameProcess.HasExited) { return }
    $timer.Stop()
    $script:gameProcess.WaitForExit()
    $code = $script:gameProcess.ExitCode
    $script:gameProcess.Dispose()
    $script:gameProcess = $null
    $play.Text = 'Play'
    $play.Enabled = $true
    if ($code -ne 0) {
        [void][Windows.Forms.MessageBox]::Show("Nitro exited with code $code. Check Open logs for details.",'Nitro')
    }
})
$form.Add_FormClosing({
    param($sender,$eventArgs)
    if ($null -ne $script:gameProcess -and -not $script:gameProcess.HasExited) {
        $eventArgs.Cancel = $true
        [void][Windows.Forms.MessageBox]::Show('Close Nitro first so the launcher can finish writing its logs.','Nitro')
    }
})
$play.Add_Click({
    try {
        $script:gameProcess = Start-Nitro (Get-Settings)
        if ($null -eq $script:gameProcess) {return}
        $play.Text = 'Running...'
        $play.Enabled = $false
        $timer.Start()
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Launcher error') }
})
$form.Controls.Add($play)
$form.AcceptButton = $play
[void]$form.ShowDialog()
$timer.Dispose()
$form.Dispose()
