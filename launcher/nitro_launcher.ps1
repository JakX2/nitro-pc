# Windows PowerShell 5.1 / WinForms. Adapted from the project's Undercover launcher.
# Source: research/wiicompiled-undercover, research/wiicompiled_undercover/undercover_launcher.ps1
# Original blob: fdc9e90ece79e8785dec78e4deccf25ba31c0cd2
param([string]$Root = 'C:\Nitro', [string]$RuntimeBin = 'C:\msys64\clang64\bin',
    [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$Root = [IO.Path]::GetFullPath($Root)
if (-not [IO.Directory]::Exists($Root)) { throw "Missing Nitro root: $Root" }
$config = Join-Path $Root 'nitro_pc.ini'
$exe = Join-Path $Root 'build-release\build\nitro.exe'
$disc = Join-Path $Root 'nitro unpacked'
$symbols = Join-Path $Root 'build-release\generated\symbols.tsv'
$keys = Join-Path $Root 'keys.txt'
$customKeys = Join-Path $Root 'nitro_keys_custom.txt'
$profileArrows = Join-Path $PSScriptRoot 'nitro_keys_arrows.txt'
$profileWasd = Join-Path $PSScriptRoot 'nitro_keys_wasd.txt'
. (Join-Path $PSScriptRoot 'nitro_custom_bindings.ps1')
$nand = Join-Path $Root 'nand'
$defaults = [ordered]@{
    window='1280x720'; fullscreen='off'; scale='1'; aspect='console'
    frames_ahead='256'; input='keyboard'; keyboard_profile='original'; audio='on'; aid_guard='on'
    audio_buffer='20'; diagnostics='off'
}
$allowed = @{
    window=@('854x480','1280x720','1600x900','1920x1080','2560x1440','3840x2160')
    fullscreen=@('off','on'); scale=@('1','2','3','4'); aspect=@('console','16:9','4:3')
    frames_ahead=@('4','16','32','64','128','256'); input=@('keyboard','pad','auto')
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
        if ($key -cnotin $defaults.Keys -or $value -cnotin $allowed[$key]) { throw "Unknown or invalid setting: $key = $value" }
        $seen[$key] = $true; $values[$key] = $value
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
    if ($settings.input -cne 'keyboard') { return $keys }
    switch -CaseSensitive ($settings.keyboard_profile) {
        'arrows' { return $profileArrows }
        'wasd' { return $profileWasd }
        'custom' { return $customKeys }
        default { return $keys }
    }
}
function Get-LaunchArguments($settings) {
    $activeKeys = Get-KeyboardPath $settings
    # All paths are fixed Windows paths; no shell evaluation or arbitrary command strings.
    $arguments = @(('"' + $disc + '"'),'--symbols',('"' + $symbols + '"'),'--nand',('"' + $nand + '"'),'--keys',('"' + $activeKeys + '"'),
        '--scale',$settings.scale,'--window',$settings.window,'--input',$settings.input,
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
    $env:NITRO_AID_GUARD = if ($settings.aid_guard -ceq 'on') { '1' } else { '0' }
    $env:NITRO_AUDIO_BUFFER_MS = $settings.audio_buffer
    $env:NITRO_PC_NUNCHUK = '0'
    $env:NITRO_PC_GAMEPAD = if ($settings.input -ceq 'pad') { '1' } else { '0' }
    [Environment]::SetEnvironmentVariable('NITRO_PC_PROMPTS',$null,'Process')
    if ($settings.input -ceq 'keyboard' -and $settings.keyboard_profile -cne 'original') {
        $env:NITRO_PC_NUNCHUK = '1'
        if ($settings.keyboard_profile -cin @('arrows','wasd')) { $env:NITRO_PC_PROMPTS = $settings.keyboard_profile }
    }
    foreach ($name in @('WIIKIT_DISCLOG','WIIKIT_AUDIODBG','NITRO_QUEUE_DIAG','NITRO_DISC_WAIT_SECONDS','WIIKIT_PROFILE')) {
        [Environment]::SetEnvironmentVariable($name,$null,'Process')
    }
    if ($settings.diagnostics -ceq 'on') {
        $env:WIIKIT_AUDIODBG = '1'; $env:NITRO_QUEUE_DIAG = '1'
    }
}
function Start-Nitro($settings) {
    foreach ($path in @($exe,$symbols,(Join-Path $disc 'sys\main.dol'),(Join-Path $disc 'sys\fst.bin'),(Join-Path $disc 'sys\boot.bin'),(Join-Path $disc 'sys\bi2.bin'),(Join-Path $disc 'sys\apploader.img'))) {
        if (-not [IO.File]::Exists($path)) { throw "Missing required file: $path" }
    }
    if (-not [IO.Directory]::Exists((Join-Path $disc 'files'))) { throw 'Missing extracted files directory' }
    if ($settings.input -ceq 'keyboard' -and $settings.keyboard_profile -cne 'original') {
        $path = Get-KeyboardPath $settings
        if (-not [IO.File]::Exists($path)) { throw "Missing keyboard profile: $path. Use Edit key bindings to create a custom profile." }
        $map = Read-NitroBindings $path
        [void]@(ConvertTo-NitroCustomKeys $map ([IO.File]::ReadAllLines($profileArrows)))
        # Fixed presets must match their prompt text. A user-edited preset belongs in custom.
        $expected = @{
            arrows='4d4dda9f6034787f0a01fa2e8e09f76c0ce2205ec62d998cb2dac66516e0fd04'
            wasd='e845cd3ad3f0a63aff61795019752431c847b4ed2c01000f2a0c047e4f6dee92'
        }
        if ($expected.ContainsKey($settings.keyboard_profile)) {
            $normalized = [IO.File]::ReadAllText($path).Replace("`r`n","`n")
            $sha = [Security.Cryptography.SHA256]::Create()
            try { $digest = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($normalized))).Replace('-','').ToLowerInvariant() }
            finally { $sha.Dispose() }
            if ($digest -cne $expected[$settings.keyboard_profile]) { throw 'The preset was modified. Restore the shipped file or use the custom profile to avoid incorrect in-game prompts.' }
        }
    }
    Save-Config $settings
    Set-LaunchEnvironment $settings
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
    Set-LaunchEnvironment $values
    Write-Output ('Executable: ' + $exe)
    Write-Output ('Arguments: ' + (Get-LaunchArguments $values))
    Write-Output "NITRO_CP_FIRST=$env:NITRO_CP_FIRST WIIKIT_STRICT_DISC=$env:WIIKIT_STRICT_DISC NITRO_AID_GUARD=$env:NITRO_AID_GUARD NITRO_AUDIO_BUFFER_MS=$env:NITRO_AUDIO_BUFFER_MS"
    Write-Output "WIIKIT_AUDIODBG=$env:WIIKIT_AUDIODBG NITRO_QUEUE_DIAG=$env:NITRO_QUEUE_DIAG"
    Write-Output "NITRO_PC_GAMEPAD=$env:NITRO_PC_GAMEPAD NITRO_PC_NUNCHUK=$env:NITRO_PC_NUNCHUK NITRO_PC_PROMPTS=$env:NITRO_PC_PROMPTS"
    exit 0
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
$clientHeight = [Math]::Min(680, [Math]::Max(300, [Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height - 80))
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
    foreach ($v in $choices) { [void]$c.Items.Add($v) }
    $current = if ($values.ContainsKey($key)) { [string]$values[$key] } else { $fallback }
    $c.SelectedItem = $current
    $form.Controls.Add($c)
    $controls[$key] = $c
}
Add-Choice 'window' 'Output / window resolution' $allowed.window $defaults.window 18
Add-Choice 'fullscreen' 'Fullscreen' $allowed.fullscreen $defaults.fullscreen 55
Add-Choice 'scale' 'Internal EFB scale (1x - 4x)' $allowed.scale $defaults.scale 92
Add-Choice 'aspect' 'Console aspect setting' $allowed.aspect $defaults.aspect 129
Add-Choice 'frames_ahead' 'Frames queued (experimental)' $allowed.frames_ahead $defaults.frames_ahead 166
Add-Choice 'input' 'Input device (pad = PC gamepad)' $allowed.input $defaults.input 203
Add-Choice 'keyboard_profile' 'Keyboard profile (new build)' $allowed.keyboard_profile $defaults.keyboard_profile 240
Add-Choice 'audio' 'Audio output' $allowed.audio $defaults.audio 277
Add-Choice 'aid_guard' 'AI interrupt guard' $allowed.aid_guard $defaults.aid_guard 314
Add-Choice 'audio_buffer' 'Audio buffer target (ms)' $allowed.audio_buffer $defaults.audio_buffer 351
Add-Choice 'diagnostics' 'Detailed diagnostics' $allowed.diagnostics $defaults.diagnostics 388
$controls['keyboard_profile'].Enabled = ([string]$controls['input'].SelectedItem -ceq 'keyboard')
$controls['input'].Add_SelectedIndexChanged({
    $controls['keyboard_profile'].Enabled = ([string]$controls['input'].SelectedItem -ceq 'keyboard')
})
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
    $note.Text = if ([string]$controls['input'].SelectedItem -ceq 'pad') {
        "PC gamepad (experimental): connect before Play. Left stick steers; RT/LT accelerate/brake; A accepts/pickup; B backs out/nitro; X also nitro; Y look back; Start pause. Classic Controller artwork remains. F11 fullscreen; Esc host pause."
    } elseif ([string]$controls['input'].SelectedItem -ceq 'auto') {
        "Auto retains the original upstream input path; use pad for the experimental PC gamepad profile or keyboard for mouse navigation and PC keyboard binds."
    } else {
        "Arrows/WASD: Space brakes/drifts; Alt/X nitro; E pickup; Q look back; R reset; Tab guest pause. Enter/click confirms, Backspace/right click goes back, IJKL navigate. Custom uses saved binds. F11 fullscreen; Esc host pause."
    }
}
Update-InputNote
$controls['input'].Add_SelectedIndexChanged({ Update-InputNote })
$note.Location = New-Object Drawing.Point(18,469)
$note.Size = New-Object Drawing.Size(480,96)
$form.Controls.Add($note)
function Get-Settings {
    $settings = @{}
    foreach ($key in $controls.Keys) {
        $value = [string]$controls[$key].SelectedItem
        if ($value -cnotin $allowed[$key]) { throw "Invalid setting: $key" }
        $settings[$key] = $value
    }
    return $settings
}
$edit = New-Object Windows.Forms.Button
$edit.Text = 'Edit key bindings'
$edit.Location = New-Object Drawing.Point(18,570)
$edit.Size = New-Object Drawing.Size(154,34)
$edit.Add_Click({
    try {
        $profile = [string]$controls['keyboard_profile'].SelectedItem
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
$logs = New-Object Windows.Forms.Button
$logs.Text = 'Open logs'
$logs.Location = New-Object Drawing.Point(184,570)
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
$reset.Location = New-Object Drawing.Point(307,570)
$reset.Size = New-Object Drawing.Size(190,34)
$reset.Add_Click({
    foreach ($key in $defaults.Keys) { $controls[$key].SelectedItem = $defaults[$key] }
    $graphicsPreset.SelectedItem = Get-CurrentGraphicsPreset $controls
})
$form.Controls.Add($reset)
$save = New-Object Windows.Forms.Button
$save.Text = 'Save settings'
$save.Location = New-Object Drawing.Point(235,620)
$save.Size = New-Object Drawing.Size(125,40)
$save.Add_Click({ try { Save-Config (Get-Settings); [void][Windows.Forms.MessageBox]::Show('Settings saved.','Nitro') } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Launcher error') } })
$form.Controls.Add($save)
$play = New-Object Windows.Forms.Button
$play.Text = 'Play'
$play.Location = New-Object Drawing.Point(372,620)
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
