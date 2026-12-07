. (Join-Path $PSScriptRoot 'nitro_pad_capture.ps1')
# Custom PC gamepad: physical positions, shared guest menu/race actions.
$script:nitroPadInputs=@('A / Cross','B / Circle','X / Square','Y / Triangle','Menu / Options','View / Share','LT / L2','RT / R2','LB / L1','RB / R1')
$script:nitroPadActions=@('Unbound','Accept / pickup','Back / nitro','Look back','Pause','Minus (original action)','Brake','Accelerate')
function Get-NitroDefaultPad { @{art='xbox'; map='1223456767|L'} }
function Convert-NitroPadConfig([string]$line) {
    if ($line -cnotmatch '^(xbox|ps4):([0-7]{10})\|([LR])$') { throw 'Invalid custom controller profile.' }
    $art=$Matches[1]; $buttons=$Matches[2]; $stick=$Matches[3]
    foreach ($required in @('1','2','3','4','6','7')) {
        if (-not $buttons.Contains($required)) { throw "Required controller action missing: $($script:nitroPadActions[[int]$required])" }
    }
    return @{art=$art;map="$buttons|$stick"}
}
function Read-NitroPadConfig([string]$path) {
    if (-not [IO.File]::Exists($path)) { return (Get-NitroDefaultPad) }
    if ((Get-Item -LiteralPath $path).Length -gt 128) { throw 'Custom controller file too large.' }
    return (Convert-NitroPadConfig ([IO.File]::ReadAllText($path).Trim()))
}
function Save-NitroPadConfig([string]$path,$config) {
    $line="$($config.art):$($config.map)"
    [void](Convert-NitroPadConfig $line)
    $tmp="$path.$([Guid]::NewGuid().ToString('N')).tmp"
    try {
        [IO.File]::WriteAllText($tmp,$line+[Environment]::NewLine,(New-Object Text.UTF8Encoding($false)))
        if ([IO.File]::Exists($path)) { [IO.File]::Replace($tmp,$path,"$path.bak") }
        else { [IO.File]::Move($tmp,$path) }
    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
}
function Get-NitroPadEditorConfig([string]$path,[string]$preset) {
    if ($preset -ceq 'pc_custom') { return (Read-NitroPadConfig $path) }
    $config=Get-NitroDefaultPad
    if ($preset -ceq 'ps4') { $config.art='ps4' }
    return $config
}
function Edit-NitroPadConfig($owner,[string]$path,[string]$preset='pc_custom',[string]$helper='',[string]$runtimeBin='',[int]$player=0) {
    $config=Get-NitroPadEditorConfig $path $preset
    $dialog=New-Object Windows.Forms.Form
    $dialog.Text=if($player -gt 0){"Nitro - Player $player controller bindings"}else{'Nitro - custom controller bindings'}
    $dialog.StartPosition='CenterParent'
    $dialog.ClientSize=New-Object Drawing.Size(520,570)
    $dialog.AutoScroll=$true
    $tip=New-Object Windows.Forms.Label
    $tip.Text='Choose an action for each physical input. Accept/pickup and Back/nitro share guest actions. Triggers preserve analog travel for pedals. D-pad remains fixed.'
    if ($player -gt 0) { $tip.Text='These bindings follow the player channel, not the physical device. Shared multiplayer artwork remains original; the artwork selection is not used in this mode.' }
    $tip.Location=New-Object Drawing.Point(12,10)
    $tip.Size=New-Object Drawing.Size(490,48)
    $dialog.Controls.Add($tip)
    $fields=@()
    for($i=0;$i -lt 12;$i++) {
        $y=65+30*$i
        $label=New-Object Windows.Forms.Label
        $label.Text=if($i -lt 10){$script:nitroPadInputs[$i]}elseif($i -eq 10){'Steering stick'}else{'Button artwork'}
        $label.Location=New-Object Drawing.Point(12,($y+4))
        $label.Size=New-Object Drawing.Size(205,24)
        $field=New-Object Windows.Forms.ComboBox
        $field.Location=New-Object Drawing.Point(220,$y)
        $field.Size=New-Object Drawing.Size(280,24)
        $field.DropDownStyle='DropDownList'
        $choices=if($i -lt 10){$script:nitroPadActions}elseif($i -eq 10){@('Left','Right')}else{@('Xbox','PS4')}
        foreach($choice in $choices){[void]$field.Items.Add($choice)}
        $field.SelectedIndex=if($i -lt 10){[int]($config.map.Substring($i,1))}elseif($i -eq 10){if($config.map.EndsWith('R')){1}else{0}}else{if($config.art -ceq 'ps4'){1}else{0}}
        $fields+= $field
        $dialog.Controls.Add($label);$dialog.Controls.Add($field)
    }
    if ($player -gt 0) { $fields[11].Enabled=$false }
    $captureAction=New-Object Windows.Forms.ComboBox
    $captureAction.DropDownStyle='DropDownList'
    $captureAction.Location=New-Object Drawing.Point(12,433)
    $captureAction.Size=New-Object Drawing.Size(260,25)
    foreach($action in $script:nitroPadActions){[void]$captureAction.Items.Add($action)}
    $captureAction.SelectedIndex=2
    $dialog.Controls.Add($captureAction)
    $capture=New-Object Windows.Forms.Button
    $capture.Text='Bind by pressing input'
    $capture.Location=New-Object Drawing.Point(280,429)
    $capture.Size=New-Object Drawing.Size(220,32)
    $capture.Add_Click({
        try {
            $result=Invoke-NitroPadCapture $dialog $helper $runtimeBin
            if ($null -ne $result) {
                $fields[$result.index].SelectedIndex=$captureAction.SelectedIndex
                if ($result.art -ceq 'xbox') { $fields[11].SelectedIndex=0 }
                elseif ($result.art -ceq 'ps4') { $fields[11].SelectedIndex=1 }
            }
        } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Controller capture') }
    })
    $dialog.Controls.Add($capture)
    $reset=New-Object Windows.Forms.Button
    $reset.Text='Reset mapping';$reset.Location=New-Object Drawing.Point(12,480)
    $reset.Size=New-Object Drawing.Size(150,34)
    $reset.Add_Click({$default=Get-NitroDefaultPad;for($i=0;$i -lt 10;$i++){$fields[$i].SelectedIndex=[int]($default.map.Substring($i,1))};$fields[10].SelectedIndex=0})
    $dialog.Controls.Add($reset)
    $save=New-Object Windows.Forms.Button
    $save.Text='Save controller';$save.Location=New-Object Drawing.Point(340,480)
    $save.Size=New-Object Drawing.Size(160,34)
    $save.DialogResult=[Windows.Forms.DialogResult]::OK
    $dialog.Controls.Add($save)
    try {
        while($dialog.ShowDialog($owner) -eq [Windows.Forms.DialogResult]::OK) {
            try {
                $digits=(@(for($i=0;$i -lt 10;$i++){$fields[$i].SelectedIndex}) -join '')
                $stick=if($fields[10].SelectedIndex -eq 1){'R'}else{'L'}
                $art=if($fields[11].SelectedIndex -eq 1){'ps4'}else{'xbox'}
                Save-NitroPadConfig $path @{art=$art;map="$digits|$stick"}
                return $true
            } catch {
                [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Invalid controller mapping')
                $dialog.DialogResult=[Windows.Forms.DialogResult]::None
            }
        }
        return $false
    } finally {$dialog.Dispose()}
}

# Each slot is saved separately from the single-player custom controller.
function Get-NitroPlayerPadPath([string]$root,[int]$player) {
    if ($player -lt 1 -or $player -gt 4) {throw 'Invalid player slot.'}
    return (Join-Path $root "nitro_pad_p$player.txt")
}
function Get-NitroPlayerPadMaps([string]$root,[string]$scheme) {
    $out=@{}
    if ($scheme -cnotin @('pc_mixed','pc_local')) {return $out}
    $first=if($scheme -ceq 'pc_mixed'){2}else{1}
    for($i=$first;$i -le 4;$i++) {
        $path=Get-NitroPlayerPadPath $root $i
        $profile=Read-NitroPadConfig $path
        $out[$i]=$profile.map
    }
    return $out
}
function Edit-NitroPlayerPad($owner,[string]$root,[string]$scheme,[string]$helper,[string]$runtimeBin) {
    $first=if($scheme -ceq 'pc_mixed'){2}else{1}
    $dialog=New-Object Windows.Forms.Form
    $dialog.Text='Nitro - player controller profiles'
    $dialog.StartPosition='CenterParent'
    $dialog.ClientSize=New-Object Drawing.Size(420,155)
    $note=New-Object Windows.Forms.Label
    $note.Text='Select a guest player slot. Controllers occupy slots in connection order; profiles follow slots, not device IDs.'
    $note.Location=New-Object Drawing.Point(12,10)
    $note.Size=New-Object Drawing.Size(395,50)
    $dialog.Controls.Add($note)
    $choice=New-Object Windows.Forms.ComboBox
    $choice.DropDownStyle='DropDownList'
    $choice.Location=New-Object Drawing.Point(12,65)
    $choice.Size=New-Object Drawing.Size(395,25)
    for($i=$first;$i -le 4;$i++){[void]$choice.Items.Add("Player $i")}
    $choice.SelectedIndex=0
    $dialog.Controls.Add($choice)
    $ok=New-Object Windows.Forms.Button
    $ok.Text='Edit selected player'
    $ok.Location=New-Object Drawing.Point(235,105)
    $ok.Size=New-Object Drawing.Size(172,33)
    $ok.DialogResult=[Windows.Forms.DialogResult]::OK
    $dialog.Controls.Add($ok)
    try {
        if($dialog.ShowDialog($owner) -ne [Windows.Forms.DialogResult]::OK){return}
        $player=$first+$choice.SelectedIndex
    } finally {$dialog.Dispose()}
    [void](Edit-NitroPadConfig $owner (Get-NitroPlayerPadPath $root $player) 'pc_custom' $helper $runtimeBin $player)
}
