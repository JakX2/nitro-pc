# Cancellable capture process; no game or disc required.
function ConvertFrom-NitroPadCapture([string]$output) {
    if ($output.Trim() -cnotmatch '^([0-9])\|(xbox|ps4|unknown)$') { throw 'Unexpected controller capture output.' }
    return @{index=[int]$Matches[1];art=$Matches[2]}
}
function Invoke-NitroPadCapture($owner,[string]$helper,[string]$runtimeBin) {
    if (-not [IO.File]::Exists($helper)) { throw 'Controller capture helper missing. Rebuild wiiboot; manual dropdowns still work.' }
    $dialog=New-Object Windows.Forms.Form
    $dialog.Text='Nitro - press a controller button'
    $dialog.StartPosition='CenterParent'
    $dialog.ClientSize=New-Object Drawing.Size(430,128)
    $dialog.FormBorderStyle='FixedDialog'
    $dialog.MaximizeBox=$false;$dialog.MinimizeBox=$false
    $label=New-Object Windows.Forms.Label
    $label.Text='Release all buttons and triggers, then press one supported input. Capture expires after 12 seconds.'
    $label.Location=New-Object Drawing.Point(12,12)
    $label.Size=New-Object Drawing.Size(405,64)
    $dialog.Controls.Add($label)
    $cancel=New-Object Windows.Forms.Button
    $cancel.Text='Cancel';$cancel.Location=New-Object Drawing.Point(310,86)
    $cancel.Size=New-Object Drawing.Size(105,30)
    $cancel.DialogResult=[Windows.Forms.DialogResult]::Cancel
    $dialog.Controls.Add($cancel);$dialog.CancelButton=$cancel
    $info=New-Object Diagnostics.ProcessStartInfo
    $info.FileName=$helper
    $info.WorkingDirectory=[IO.Path]::GetDirectoryName($helper)
    $info.UseShellExecute=$false;$info.CreateNoWindow=$true
    $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
    if ($runtimeBin -and [IO.Directory]::Exists($runtimeBin)) {
        $info.EnvironmentVariables['PATH']="$runtimeBin;$($info.EnvironmentVariables['PATH'])"
    }
    $process=New-Object Diagnostics.Process
    $process.StartInfo=$info
    $timer=New-Object Windows.Forms.Timer
    $timer.Interval=100
    $state=@{started=$false;result=$null;failure=$null}
    $timer.Add_Tick({
        if (-not $state.started -or -not $process.HasExited) { return }
        $timer.Stop()
        try {
            $output=$process.StandardOutput.ReadToEnd()
            $errorOutput=$process.StandardError.ReadToEnd()
            if ($process.ExitCode -eq 0) { $state.result=ConvertFrom-NitroPadCapture $output }
            elseif ($process.ExitCode -eq 3) { $state.failure='No supported controller input captured. Connect a controller, release all buttons, then try again.' }
            else { $state.failure="Controller capture failed (exit $($process.ExitCode)). $errorOutput" }
        } catch { $state.failure=$_.Exception.Message }
        $dialog.DialogResult=[Windows.Forms.DialogResult]::OK
    })
    $dialog.Add_Shown({
        try {
            $state.started=$process.Start()
            if (-not $state.started) { throw 'Could not start controller capture.' }
            $timer.Start()
        } catch {
            $state.failure=$_.Exception.Message
            $dialog.DialogResult=[Windows.Forms.DialogResult]::OK
        }
    })
    try {
        $choice=$dialog.ShowDialog($owner)
        if ($choice -ne [Windows.Forms.DialogResult]::OK) { return $null }
        if ($state.failure) { throw $state.failure }
        return $state.result
    } finally {
        $timer.Stop();$timer.Dispose()
        if ($state.started -and -not $process.HasExited) {
            try { $process.Kill();$process.WaitForExit() } catch {}
        }
        $process.Dispose();$dialog.Dispose()
    }
}

function ConvertFrom-NitroPadDetection([string]$output) {
    if ($output.Trim() -cnotmatch '^(none|xbox|ps4|generic)\|([0-9]{1,6})$') { throw 'Unexpected controller detection output.' }
    $scheme=$Matches[1];$count=[int]$Matches[2]
    if (($scheme -ceq 'none') -ne ($count -eq 0)) {throw 'Inconsistent detected controller count.'}
    return @{scheme=$scheme;count=$count}
}
function Get-NitroDetectedPad([string]$helper,[string]$runtimeBin) {
    if (-not [IO.File]::Exists($helper)) {throw 'Controller detection helper missing. Rebuild wiiboot or select an explicit input scheme.'}
    $info=New-Object Diagnostics.ProcessStartInfo
    $info.FileName=$helper;$info.Arguments='--detect'
    $info.WorkingDirectory=[IO.Path]::GetDirectoryName($helper)
    $info.UseShellExecute=$false;$info.CreateNoWindow=$true
    $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
    if ($runtimeBin -and [IO.Directory]::Exists($runtimeBin)) {$info.EnvironmentVariables['PATH']="$runtimeBin;$($info.EnvironmentVariables['PATH'])"}
    $process=New-Object Diagnostics.Process
    $process.StartInfo=$info
    try {
        if (-not $process.Start()) {throw 'Could not start controller detection.'}
        if (-not $process.WaitForExit(4000)) {
            $process.Kill();$process.WaitForExit()
            throw 'Controller detection timed out. Select an explicit input scheme.'
        }
        if ($process.ExitCode -ne 0) {throw "Controller detection failed (exit $($process.ExitCode)): $($process.StandardError.ReadToEnd())"}
        return (ConvertFrom-NitroPadDetection $process.StandardOutput.ReadToEnd())
    } finally {$process.Dispose()}
}
