# Windows PowerShell 5.1+, no game data or WinForms required.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'nitro_control_schemes.ps1')
$launcher=Join-Path $PSScriptRoot 'nitro_launcher.ps1'
$root=Join-Path ([IO.Path]::GetTempPath()) ('nitro-schemes-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
function Assert-Equal($actual,$expected,[string]$message) {
    if ($actual -cne $expected) { throw "$message expected '$expected', got '$actual'" }
}
try {
    foreach ($id in $script:nitroSchemes.Keys) {
        Assert-Equal (Get-NitroSchemeId $script:nitroSchemes[$id]) $id 'Label round trip'
        foreach ($profile in @('original','arrows','wasd','custom')) {
            $plan=Get-NitroInputPlan $id $profile
            $expectedInput='keyboard'; $expectedProfile='original'
            $expectedPc='0'; $expectedClassic='0'; $expectedNunchuk='0'; $expectedPrompts=''
            if ($id -cin @('xbox','ps4','pc_auto')) { $expectedInput='pad'; $expectedPc='1' }
            elseif ($id -ceq 'wii_classic') { $expectedInput='pad'; $expectedClassic='1' }
            elseif ($id -ceq 'legacy_auto') { $expectedInput='auto' }
            elseif ($id -ceq 'wii_nunchuk') { $expectedProfile='arrows'; $expectedNunchuk='1' }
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
    function Test-DryRun([string]$ini,[string]$expectedId,[string]$expectedInput,[string]$expectedFlags) {
        $path=Join-Path $root 'nitro_pc.ini'
        [IO.File]::WriteAllText($path,$ini,(New-Object Text.UTF8Encoding($false)))
        $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $launcher -Root $root -DryRun
        if ($LASTEXITCODE -ne 0) { throw "DryRun failed: $ini" }
        $text=$output -join [Environment]::NewLine
        if (-not $text.Contains("control_scheme=$expectedId ") -or -not $text.Contains("--input $expectedInput ") -or -not $text.Contains($expectedFlags)) {
            throw "Unexpected launch plan: $text"
        }
        Assert-Equal ([IO.File]::ReadAllText($path)) $ini 'DryRun must not rewrite INI'
    }
    Test-DryRun "input = pad" 'pc_auto' 'pad' 'NITRO_PC_GAMEPAD=1 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0'
    Test-DryRun "input = auto" 'legacy_auto' 'auto' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0'
    Test-DryRun "input = keyboard" 'keyboard' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0'
    Test-DryRun ("input = pad"+[Environment]::NewLine+"control_scheme = ps4") 'ps4' 'pad' 'NITRO_PC_GAMEPAD=1 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=0'
    Test-DryRun ("control_scheme = wii_classic"+[Environment]::NewLine+"input = pad") 'wii_classic' 'pad' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=1 NITRO_PC_NUNCHUK=0'
    Test-DryRun ("control_scheme = keyboard"+[Environment]::NewLine+"keyboard_profile = wasd") 'keyboard' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS=wasd'
    Test-DryRun "control_scheme = wii_nunchuk" 'wii_nunchuk' 'keyboard' 'NITRO_PC_GAMEPAD=0 NITRO_WII_CLASSIC=0 NITRO_PC_NUNCHUK=1 NITRO_PC_PROMPTS='
    Write-Host 'NITRO_SCHEMES_TEST passed all 32 input plans, seven launcher dry runs and legacy migration'
} finally { Remove-Item -LiteralPath $root -Recurse -Force }
