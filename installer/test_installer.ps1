# Exercise Inno Setup with synthetic files only; never use retail data in CI.
$ErrorActionPreference='Stop'
$iscc=Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'
if(-not (Test-Path -LiteralPath $iscc)) {
    choco install innosetup -y --no-progress
    if($LASTEXITCODE -ne 0){throw 'Inno Setup installation failed'}
}
if(-not (Test-Path -LiteralPath $iscc)) {
    $candidate=Get-Command ISCC.exe -ErrorAction SilentlyContinue
    if($candidate){$iscc=$candidate.Source}
}
if(-not (Test-Path -LiteralPath $iscc)){throw 'ISCC.exe not found'}
$root=Join-Path $env:RUNNER_TEMP ('nitro-installer-'+[Guid]::NewGuid().ToString('N'))
$payload=Join-Path $root 'Fake Payload'
$output=Join-Path $root 'Installer Output'
$target=Join-Path $root 'Installed Game'
$log=Join-Path $root 'install.log'
[void][IO.Directory]::CreateDirectory((Join-Path $payload 'game-data\sys'))
[void][IO.Directory]::CreateDirectory((Join-Path $payload 'launcher'))
[void][IO.Directory]::CreateDirectory($output)
# Valid executables for icons and Restart Manager; never actually launched.
Copy-Item (Join-Path $env:SystemRoot 'System32\where.exe') (Join-Path $payload 'nitro.exe')
[IO.File]::WriteAllText((Join-Path $payload 'Nitro Launcher.cmd'),'@echo off')
[IO.File]::WriteAllText((Join-Path $payload 'launcher\nitro_launcher.ps1'),'# fixture')
# Poison files: the explicit installer allowlist must not include these.
[IO.File]::WriteAllText((Join-Path $payload 'game-data\sys\main.dol'),'synthetic')
[IO.File]::WriteAllText((Join-Path $payload 'nfsnitro.ico'),'private')
[IO.File]::WriteAllText((Join-Path $payload 'symbols.tsv'),'fixture')
[IO.File]::WriteAllText((Join-Path $payload 'GAME-DATA.txt'),'instructions')
Copy-Item (Join-Path $payload 'nitro.exe') (Join-Path $payload 'nitro-pad-capture.exe')
Copy-Item (Join-Path $payload 'nitro.exe') (Join-Path $payload 'nitro-disc-import.exe')
[IO.File]::WriteAllText((Join-Path $payload 'EXTRACTOR-LICENSES.txt'),'notices')
Copy-Item (Join-Path $env:SystemRoot 'System32\version.dll') (Join-Path $payload 'fixture.dll')
foreach($name in @('nitro_control_schemes.ps1','nitro_custom_bindings.ps1','nitro_custom_pad.ps1','nitro_pad_capture.ps1','NitroKeyCapture.cs','nitro_data_import.ps1','NitroDataImport.cs','nitro_keys_arrows.txt','nitro_keys_wasd.txt','nitro_keys_wii_classic.txt','extra.ps1')){
    [IO.File]::WriteAllText((Join-Path $payload "launcher\$name"),'fixture')
}
$script=Join-Path $PSScriptRoot 'Nitro.iss'
& $iscc "/DPayloadDir=$payload" "/O$output" $script
if($LASTEXITCODE -ne 0){throw 'Installer compilation failed'}
$setup=Join-Path $output 'Nitro-PC-Preview-Setup.exe'
function Install-Fixture {
    $p=Start-Process -FilePath $setup -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /NOCLOSEAPPLICATIONS /TASKS=desktopicon /DIR=`"$target`" /LOG=`"$log`"" -Wait -PassThru
    if($p.ExitCode -ne 0){throw "Installer exit $($p.ExitCode)"}
}
$desktop=[Environment]::GetFolderPath('DesktopDirectory')
$desktopGame=Join-Path $desktop 'Nitro PC.lnk'
$desktopSettings=Join-Path $desktop 'Nitro Settings.lnk'
try {
    Install-Fixture
    foreach($link in @($desktopGame,$desktopSettings)){
        if(-not (Test-Path -LiteralPath $link)){throw "Missing desktop shortcut: $link"}
    }
    $shell=New-Object -ComObject WScript.Shell
    $gameLink=$shell.CreateShortcut($desktopGame)
    $settingsLink=$shell.CreateShortcut($desktopSettings)
    if($gameLink.TargetPath -ine (Join-Path $target 'nitro.exe')){throw 'Wrong game shortcut target'}
    if($settingsLink.TargetPath -ine (Join-Path $target 'Nitro Launcher.cmd')){throw 'Wrong settings shortcut target'}
    if($settingsLink.WorkingDirectory -ine $target){throw 'Wrong settings working directory'}
    if(-not (Test-Path (Join-Path $target 'nitro.exe')) -or -not (Test-Path (Join-Path $target 'game-data'))){throw 'Installation missing files'}
    foreach($name in @('game-data\sys\main.dol','nfsnitro.ico','launcher\extra.ps1')){
        if(Test-Path (Join-Path $target $name)){throw "Prohibited payload file installed: $name"}
    }
    # User-supplied disc data must survive update and uninstall.
    [void][IO.Directory]::CreateDirectory((Join-Path $target 'game-data\sys'))
    $userDol=Join-Path $target 'game-data\sys\main.dol'
    [IO.File]::WriteAllText($userDol,'user-owned fixture')
    $ini=Join-Path $target 'nitro_pc.ini'
    $saveDir=Join-Path $target 'nand'
    [void][IO.Directory]::CreateDirectory($saveDir)
    $save=Join-Path $saveDir 'fixture.save'
    [IO.File]::WriteAllText($ini,'saved settings')
    [IO.File]::WriteAllText($save,'saved progress')
    Install-Fixture
    if([IO.File]::ReadAllText($ini) -cne 'saved settings' -or [IO.File]::ReadAllText($save) -cne 'saved progress'){throw 'Upgrade overwrote user data'}
    if([IO.File]::ReadAllText($userDol) -cne 'user-owned fixture'){throw 'Upgrade overwrote game data'}
    $uninstaller=Get-ChildItem -LiteralPath $target -Filter 'unins*.exe' | Select-Object -First 1
    if(-not $uninstaller){throw 'Uninstaller missing'}
    $p=Start-Process -FilePath $uninstaller.FullName -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
    if($p.ExitCode -ne 0){throw "Uninstaller exit $($p.ExitCode)"}
    if((Test-Path (Join-Path $target 'nitro.exe')) -or [IO.File]::ReadAllText($ini) -cne 'saved settings' -or [IO.File]::ReadAllText($save) -cne 'saved progress'){throw 'Uninstall did not preserve user data'}
    if([IO.File]::ReadAllText($userDol) -cne 'user-owned fixture'){throw 'Uninstall removed game data'}
    if((Test-Path -LiteralPath $desktopGame) -or (Test-Path -LiteralPath $desktopSettings)){throw 'Uninstall left desktop shortcuts'}
    Write-Host 'NITRO_INSTALLER_SMOKE_OK install, upgrade, uninstall and user data preservation'
} finally {
    if(Test-Path $log){Get-Content $log -Tail 25}
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
