# Invoked by the actual Win32 helper in CI, not a game launcher.
param([string]$Root,[switch]$PlayNow)
$ErrorActionPreference='Stop'
$expected=Split-Path -Parent $PSScriptRoot
if(-not $PlayNow -or [IO.Path]::GetFullPath($Root) -cne [IO.Path]::GetFullPath($expected)) {exit 17}
if([IO.Directory]::GetCurrentDirectory() -ine $expected) {exit 18}
exit 0
