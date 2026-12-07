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
[IO.File]::WriteAllText((Join-Path $payload 'game-data\sys\main.dol'),'synthetic')
$script=Join-Path $PSScriptRoot 'Nitro.iss'
& $iscc "/DPayloadDir=$payload" "/O$output" $script
if($LASTEXITCODE -ne 0){throw 'Installer compilation failed'}
$setup=Join-Path $output 'Nitro-PC-Preview-Setup.exe'
function Install-Fixture {
    $p=Start-Process -FilePath $setup -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /NOCLOSEAPPLICATIONS /DIR=`"$target`" /LOG=`"$log`"" -Wait -PassThru
    if($p.ExitCode -ne 0){throw "Installer exit $($p.ExitCode)"}
}
try {
    Install-Fixture
    if(-not (Test-Path (Join-Path $target 'nitro.exe')) -or -not (Test-Path (Join-Path $target 'game-data\sys\main.dol'))){throw 'Installation missing files'}
    $ini=Join-Path $target 'nitro_pc.ini'
    $saveDir=Join-Path $target 'nand'
    [void][IO.Directory]::CreateDirectory($saveDir)
    $save=Join-Path $saveDir 'fixture.save'
    [IO.File]::WriteAllText($ini,'saved settings')
    [IO.File]::WriteAllText($save,'saved progress')
    Install-Fixture
    if([IO.File]::ReadAllText($ini) -cne 'saved settings' -or [IO.File]::ReadAllText($save) -cne 'saved progress'){throw 'Upgrade overwrote user data'}
    $uninstaller=Get-ChildItem -LiteralPath $target -Filter 'unins*.exe' | Select-Object -First 1
    if(-not $uninstaller){throw 'Uninstaller missing'}
    $p=Start-Process -FilePath $uninstaller.FullName -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
    if($p.ExitCode -ne 0){throw "Uninstaller exit $($p.ExitCode)"}
    if((Test-Path (Join-Path $target 'nitro.exe')) -or [IO.File]::ReadAllText($ini) -cne 'saved settings' -or [IO.File]::ReadAllText($save) -cne 'saved progress'){throw 'Uninstall did not preserve user data'}
    Write-Host 'NITRO_INSTALLER_SMOKE_OK install, upgrade, uninstall and user data preservation'
} finally {
    if(Test-Path $log){Get-Content $log -Tail 25}
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
