# Compile the production importer and exercise it against synthetic FSTs.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'nitro_data_import.ps1')
Initialize-NitroDataImport
$root=Join-Path ([IO.Path]::GetTempPath()) ('nitro-data-'+[Guid]::NewGuid().ToString('N'))
$source=Join-Path $root 'Extracted disc'
$dest=Join-Path $root 'Installed Game\game-data'
function BE([uint32]$value) {
    $b=[BitConverter]::GetBytes($value)
    if([BitConverter]::IsLittleEndian){[Array]::Reverse($b)}
    return $b
}
function Assert-Fails([scriptblock]$action,[string]$message) {
    $failed=$false
    try {& $action | Out-Null} catch {$failed=$true}
    if(-not $failed){throw $message}
}
try {
    [void][IO.Directory]::CreateDirectory((Join-Path $source 'sys'))
    [void][IO.Directory]::CreateDirectory((Join-Path $source 'files\cars'))
    [void][IO.Directory]::CreateDirectory($dest)
    foreach($name in @('main.dol','bi2.bin','apploader.img')){
        [IO.File]::WriteAllText((Join-Path $source "sys\$name"),'fixture')
    }
    [IO.File]::WriteAllText((Join-Path $source 'sys\boot.bin'),'R7XE69')
    [IO.File]::WriteAllBytes((Join-Path $source 'ticket.bin'),[byte[]]::new(0x2a4))
    [IO.File]::WriteAllBytes((Join-Path $source 'tmd.bin'),[byte[]]::new(0x1e4))
    [IO.File]::WriteAllBytes((Join-Path $source 'files\cars\a.bin'),[byte[]](1,2,3))
    [IO.File]::WriteAllBytes((Join-Path $source 'files\empty.bin'),[byte[]]@())
    [IO.File]::WriteAllText((Join-Path $source 'files\private.bin'),'not in FST')
    # root; directory cars; a.bin; empty.bin. Names at offsets 0,5,11.
    $fst=[byte[]]((BE 0x01000000)+(BE 0)+(BE 4)+(BE 0x01000000)+(BE 0)+(BE 3)+(BE 5)+(BE 0)+(BE 3)+(BE 11)+(BE 0)+(BE 0)+[Text.Encoding]::ASCII.GetBytes("cars$([char]0)a.bin$([char]0)empty.bin$([char]0)"))
    $fstPath=Join-Path $source 'sys\fst.bin'
    [IO.File]::WriteAllBytes($fstPath,$fst)
    $hash=(Get-FileHash -LiteralPath (Join-Path $source 'sys\main.dol')).Hash
    if([NitroDataImport]::ValidateForTest($source,$hash) -ne 9){throw 'Wrong file count'}
    Assert-Fails { [NitroDataImport]::Validate($source) } 'Synthetic disc accepted as retail'
    if([NitroDataImport]::Import($source,$dest,$hash,$null) -ne 9){throw 'Import failed'}
    if([NitroDataImport]::ValidateForTest($dest,$hash) -ne 9){throw 'Imported files invalid'}
    if((Get-Item (Join-Path $dest 'ticket.bin')).Length -ne 0x2a4 -or (Get-Item (Join-Path $dest 'tmd.bin')).Length -ne 0x1e4){throw 'Missing IOS metadata'}
    if(Test-Path (Join-Path $dest 'files\private.bin')){throw 'Unlisted file copied'}
    if(-not (Test-Path (Join-Path $source 'files\private.bin'))){throw 'Source changed'}
    Assert-Fails {[NitroDataImport]::Import($source,$dest,$hash,$null)} 'Overwrote existing game-data'
    $badDest=Join-Path $root 'Rejected\game-data'
    Remove-Item -LiteralPath (Join-Path $source 'tmd.bin')
    Assert-Fails {[NitroDataImport]::Import($source,$badDest,$hash,$null)} 'Missing TMD accepted'
    [IO.File]::WriteAllBytes((Join-Path $source 'tmd.bin'),[byte[]]::new(0x1e4))
    [IO.File]::WriteAllBytes((Join-Path $source 'files\cars\a.bin'),[byte[]](1,2))
    Assert-Fails {[NitroDataImport]::Import($source,$badDest,$hash,$null)} 'Wrong file size accepted'
    if(Test-Path $badDest){throw 'Partial destination published'}
    [IO.File]::WriteAllBytes((Join-Path $source 'files\cars\a.bin'),[byte[]](1,2,3))
    $bad=[byte[]]$fst.Clone()
    $bad[48]=46;$bad[49]=46;$bad[50]=0
    [IO.File]::WriteAllBytes($fstPath,$bad)
    Assert-Fails {[NitroDataImport]::Import($source,$badDest,$hash,$null)} 'Traversal FST accepted'
    [IO.File]::WriteAllBytes($fstPath,$fst)
    Assert-Fails {[NitroDataImport]::Import($source,(Join-Path $source 'nested'),$hash,$null)} 'Nested destination accepted'
    Write-Host 'NITRO_DATA_IMPORT_TEST_OK retail guard, exact inventory, invalid paths, wrong sizes and overwrite protection'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
