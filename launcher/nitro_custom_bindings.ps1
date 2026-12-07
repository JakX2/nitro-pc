# Adapted from Undercover's pc_custom_bindings.ps1, blob 473169778ac5c3f64ae9e02c0a66ffc9841db974.
# Nitro uses the original Remote + Nunchuk action mapping.
$script:nitroBindingLabels = [ordered]@{
    'A'='Accelerate / menu accept (A)'
    'B'='Brake / drift / menu back (B)'
    'Stick Left'='Steer left'
    'Stick Right'='Steer right'
    'Shake'='Nitro'
    'Z'='Use pickup / drag shift up'
    'C'='Look back / drag shift down'
    'Minus'='Reset car'
    'Plus'='Game pause'
    'Up'='D-pad up'
    'Down'='D-pad down'
    'Left'='D-pad left'
    'Right'='D-pad right'
    'Stick Up'='Stick up (menu)'
    'Stick Down'='Stick down (menu)'
    '1'='Remote 1'
    '2'='Remote 2'
}
function Get-NitroBindingNames {
    @('A','B','C','D','E','F','G','H','I','J','K','L','M','N','O','P','Q','R','S','T','U','V','W','X','Y','Z',
      '0','1','2','3','4','5','6','7','8','9','Return','Keypad Enter','Backspace','Space','Tab',
      'Up','Down','Left','Right','Left Shift','Right Shift','Left Ctrl','Right Ctrl','Left Alt','Right Alt',
      'Insert','Delete','Home','End','PageUp','PageDown','Keypad 0','Keypad 1','Keypad 2','Keypad 3',
      'Keypad 4','Keypad 5','Keypad 6','Keypad 7','Keypad 8','Keypad 9',
      'Mouse Left','Mouse Right','Mouse Middle','Mouse X1','Mouse X2')
}
function Read-NitroBindings([string]$path) {
    if (-not [IO.File]::Exists($path)) { throw "Missing binding file: $path" }
    if ((Get-Item -LiteralPath $path).Length -gt 16384) { throw 'Binding file too large' }
    $map = @{}
    $remote = $false
    foreach ($line in [IO.File]::ReadAllLines($path)) {
        if ($line -match '^\s*(?:#.*)?$') { continue }
        if ($line -match '^\s*\[(.*?)\]\s*$') {
            if ($remote -or $Matches[1] -cne 'Wii Remote') { throw 'Expected one Wii Remote section' }
            $remote = $true; continue
        }
        if (-not $remote -or $line -notmatch '^\s*([^#;=]+?)\s*=\s*(.*?)\s*$') { throw 'Invalid key file line' }
        $key=$Matches[1].Trim()
        if ($key -cnotin $script:nitroBindingLabels.Keys -or $map.ContainsKey($key)) { throw "Unknown or duplicate virtual control: $key" }
        $map[$key]=$Matches[2]
    }
    foreach ($key in $script:nitroBindingLabels.Keys) {
        if (-not $map.ContainsKey($key)) { throw "Missing virtual control: $key" }
    }
    return $map
}
function ConvertTo-NitroCustomKeys($map,[string[]]$template) {
    $known = @(Get-NitroBindingNames)
    $used = @{}
    $clean = @{}
    foreach ($key in $script:nitroBindingLabels.Keys) {
        if (-not $map.ContainsKey($key)) { throw "Missing virtual control: $key" }
        $value = ([string]$map[$key]).Trim()
        $names = @()
        if ($value) {
            foreach ($part in $value.Split(',')) {
                $name=$part.Trim()
                if ($known -cnotcontains $name) { throw "Unknown or reserved key '$name' for $key. Use SDL names exactly as listed." }
                if ($used.ContainsKey($name)) { throw "Key '$name' is already assigned to $($used[$name])." }
                $used[$name]=$key
                $names += $name
            }
        }
        if ($key -cin @('A','B','Plus','Stick Left','Stick Right','Shake') -and -not $names.Count) {
            throw "$key must have at least one key."
        }
        $clean[$key]=$names -join ', '
    }
    # Keep mouse and keyboard menu aliases reachable regardless of driving bindings.
    $menuAliases = @{'Return'='A';'Mouse Left'='A';'Backspace'='B';'Mouse Right'='B'}
    foreach ($name in $menuAliases.Keys) {
        if (-not $used.ContainsKey($name) -or $used[$name] -cne $menuAliases[$name]) {
            throw "Keep $name on $($menuAliases[$name]) for mouse and keyboard menus."
        }
    }
    # Do not let fixed menu aliases alone satisfy the throttle/brake requirement.
    foreach ($key in @('A','B')) {
        $driving = @($clean[$key].Split(',') | ForEach-Object {$_.Trim()} |
            Where-Object { $_ -notin @('Return','Keypad Enter','Backspace','Mouse Left','Mouse Right') })
        if (-not $driving.Count) { throw "$key needs a driving key as well as its menu aliases." }
    }
    # Keep the canonical Remote section; the runtime supplies unused Classic defaults.
    $remote=$false
    $seen=@{}
    foreach ($line in $template) {
        if ($line -match '^\s*\[(.*?)\]\s*$') { $remote=$Matches[1] -ceq 'Wii Remote' }
        if ($remote -and $line -match '^\s*([^#;=]+?)\s*=') {
            $key=$Matches[1].Trim()
            if ($clean.ContainsKey($key)) {
                if ($seen.ContainsKey($key)) { throw "Duplicate template control: $key" }
                $seen[$key]=$true
                "$key = $($clean[$key])"
                continue
            }
        }
        $line
    }
    if ($seen.Count -ne $clean.Count) { throw 'Incomplete Wii Remote template' }
}
# Serialize only the first actual driving/action key, never the menu aliases.
function Get-NitroCustomArtwork($map,[string[]]$template) {
    [void]@(ConvertTo-NitroCustomKeys $map $template)
    $keys=@()
    foreach ($action in @('A','B','Z','Shake','C','Minus','Plus')) {
        $names=@(([string]$map[$action]).Split(',') | ForEach-Object {$_.Trim()} | Where-Object { $_ })
        if ($action -cin @('A','B')) {
            $names=@($names | Where-Object { $_ -cnotin @('Return','Keypad Enter','Backspace','Mouse Left','Mouse Right') })
        }
        $keys += $(if ($names.Count) {$names[0]} else {'-'})
    }
    # Match the four primary navigation keys. Keep the legacy IJKL
    # encoding for saved custom profiles; new presets use 2 or 3.
    $nav=(@(foreach ($action in @('Up','Left','Down','Right')) {
        ([string]$map[$action]).Split(',')[0].Trim()
    }) -join '|')
    $keys += $(switch -CaseSensitive ($nav) {
        'I|J|K|L' {'1'}
        'W|A|S|D' {'2'}
        'Up|Left|Down|Right' {'3'}
        default {'0'}
    })
    return ($keys -join '|')
}
function Save-NitroCustomKeys([string]$path,$map,[string]$templatePath) {
    $output = @(ConvertTo-NitroCustomKeys $map ([IO.File]::ReadAllLines($templatePath)))
    $tmp = "$path.$([Guid]::NewGuid().ToString('N')).tmp"
    try {
        [IO.File]::WriteAllLines($tmp,[string[]]$output,(New-Object Text.UTF8Encoding($false)))
        if ([IO.File]::Exists($path)) { [IO.File]::Replace($tmp,$path,"$path.bak") }
        else { [IO.File]::Move($tmp,$path) }
    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
}
# Capture changes the primary binding; retain the required menu aliases.
function Get-NitroCapturedBinding([string]$control,[string]$name) {
    if ($control -cnotin $script:nitroBindingLabels.Keys -or $name -cnotin @(Get-NitroBindingNames)) { throw 'Unsupported captured binding.' }
    if ($name -cin @('Return','Backspace','Mouse Left','Mouse Right')) { throw 'That key is reserved as a menu alias. Choose another primary key.' }
    if ($control -ceq 'A') { return "$name, Return, Mouse Left" }
    if ($control -ceq 'B') { return "$name, Backspace, Mouse Right" }
    return $name
}
function Edit-NitroCustomKeys($owner,[string]$path,[string]$arrow,[string]$wasd,[string]$preset) {
    if (-not ('NitroKeyCapture' -as [type])) {
        Add-Type -Path (Join-Path $PSScriptRoot 'NitroKeyCapture.cs') -ReferencedAssemblies @('System.Windows.Forms.dll','System.Drawing.dll')
    }
    $source=if ($preset -ceq 'custom' -and [IO.File]::Exists($path)) { $path } elseif ($preset -ceq 'wasd') { $wasd } else { $arrow }
    try { $map=Read-NitroBindings $source }
    catch {
        [void][Windows.Forms.MessageBox]::Show('Custom profile could not be read. Loading the arrow preset for editing. Your file is untouched until saved.','Custom bindings')
        $map=Read-NitroBindings $arrow
    }
    $dialog=New-Object Windows.Forms.Form
    $dialog.Text='Nitro - custom keyboard bindings'
    $dialog.StartPosition='CenterParent'
    $dialog.ClientSize=New-Object Drawing.Size(680,([Math]::Min(780,[Math]::Max(300,[Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height-100))))
    $dialog.AutoScroll=$true
    $tip=New-Object Windows.Forms.Label
    $tip.Text='Set key captures a physical keyboard key and replaces the primary binding. Type comma-separated alternate keys or mouse buttons manually. Blank means unbound. Escape and F-keys are reserved.'
    $tip.Location=New-Object Drawing.Point(12,12)
    $tip.Size=New-Object Drawing.Size(640,48)
    $dialog.Controls.Add($tip)
    $fields=@{}
    $y=68
    foreach ($key in $script:nitroBindingLabels.Keys) {
        $label=New-Object Windows.Forms.Label
        $label.Text=$script:nitroBindingLabels[$key]
        $label.Location=New-Object Drawing.Point(12,($y+4))
        $label.Size=New-Object Drawing.Size(230,25)
        $field=New-Object Windows.Forms.TextBox
        $field.Location=New-Object Drawing.Point(248,$y)
        $field.Size=New-Object Drawing.Size(305,25)
        $field.Text=[string]$map[$key]
        $field.MaxLength=160
        $fields[$key]=$field
        $dialog.Controls.Add($label);$dialog.Controls.Add($field)
        $capture=New-Object Windows.Forms.Button
        $capture.Text='Set key'
        $capture.Location=New-Object Drawing.Point(560,$y)
        $capture.Size=New-Object Drawing.Size(90,25)
        $capture.Tag=[pscustomobject]@{Control=$key;Field=$field;Owner=$dialog}
        $capture.Add_Click({
            param($sender,$event)
            try {
                $name=[NitroKeyCapture]::Capture($sender.Tag.Owner)
                if ($name) { $sender.Tag.Field.Text=Get-NitroCapturedBinding $sender.Tag.Control $name }
            } catch {
                [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Key capture')
            }
        })
        $dialog.Controls.Add($capture)
        $y+=30
    }
    $hint=New-Object Windows.Forms.Button
    $hint.Text='Key names'
    $hint.Location=New-Object Drawing.Point(12,$y)
    $hint.Size=New-Object Drawing.Size(110,30)
    $hint.Tag=(Get-NitroBindingNames) -join ', '
    $hint.Add_Click({ param($sender,$event) [void][Windows.Forms.MessageBox]::Show([string]$sender.Tag,'Supported key names') })
    $dialog.Controls.Add($hint)
    $reset=New-Object Windows.Forms.Button
    $reset.Text='Reset arrows'
    $reset.Location=New-Object Drawing.Point(130,$y)
    $reset.Size=New-Object Drawing.Size(110,30)
    $reset.Tag=[pscustomobject]@{Map=(Read-NitroBindings $arrow);Fields=$fields}
    $reset.Add_Click({ param($sender,$event) foreach ($key in $sender.Tag.Fields.Keys) { $sender.Tag.Fields[$key].Text=$sender.Tag.Map[$key] } })
    $dialog.Controls.Add($reset)
    $resetW=New-Object Windows.Forms.Button
    $resetW.Text='Reset WASD'
    $resetW.Location=New-Object Drawing.Point(248,$y)
    $resetW.Size=New-Object Drawing.Size(110,30)
    $resetW.Tag=[pscustomobject]@{Map=(Read-NitroBindings $wasd);Fields=$fields}
    $resetW.Add_Click({ param($sender,$event) foreach ($key in $sender.Tag.Fields.Keys) { $sender.Tag.Fields[$key].Text=$sender.Tag.Map[$key] } })
    $dialog.Controls.Add($resetW)
    $save=New-Object Windows.Forms.Button
    $save.Text='Save custom'
    $save.Location=New-Object Drawing.Point(372,$y)
    $save.Size=New-Object Drawing.Size(110,30)
    $save.DialogResult=[Windows.Forms.DialogResult]::OK
    $dialog.Controls.Add($save)
    try {
        while ($dialog.ShowDialog($owner) -eq [Windows.Forms.DialogResult]::OK) {
            try {
                $edited=@{};foreach ($key in $fields.Keys) { $edited[$key]=$fields[$key].Text }
                Save-NitroCustomKeys $path $edited $arrow
                return $true
            } catch {
                [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Invalid bindings')
                $dialog.DialogResult=[Windows.Forms.DialogResult]::None
            }
        }
        return $false
    } finally { $dialog.Dispose() }
}
