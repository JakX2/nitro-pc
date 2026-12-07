# Nitro PC launcher (first development version)

Run `Nitro Launcher.cmd` from the repository root in Explorer, or open
the PowerShell script directly. No game recompilation, Python, MSYS2
terminal or new runtime patches are required if the current
`C:\Nitro\build-release\build\nitro.exe` is already built with the
experimental audio switches. Windows PowerShell 5.1 and WinForms are
used. The CMD wrapper uses ExecutionPolicy Bypass for this invocation
only; it does not change Windows policy permanently.

From CLANG64:

    cd ~/nitro-pc
    git pull
    explorer.exe .

Double-click Nitro Launcher.cmd. For a terminal-only argument preview:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File launcher/nitro_launcher.ps1 -DryRun

The defaults match the tested B configuration (1x EFB, 1280x720 window,
keyboard, 256 frame queue, AID guard on, 20 ms audio buffer). The 256
limit is retained conservatively, not an actual latency measurement.
The latest combined 4x / 4-frame test showed a long AX stall, so small
queues remain experimental. The AI guard is helpful but not a proven
complete long-session fix.

## Available settings

* Original / Performance / High Quality / Custom presets set only the
  supported internal EFB scale (1/2/4; manual 3 also available).
* 854x480 through 3840x2160 output window, fullscreen, console/16:9/4:3.
  Fullscreen uses WiiKit behavior; output window selection is not a
  guarantee of exclusive fullscreen mode. Explicit aspect can persist
  to NAND SYSCONF.
* Keyboard, SDL pad or auto. Pad/auto support and game-specific
  mappings remain unqualified. Edit key bindings opens the actual
  WiiKit keys.txt in Notepad; launch once if absent. Original bindings
  and prompts retained. No Undercover-specific key profile is imposed.
* Audio on/off, guard on/off, 20/40/60/80 ms buffer target, detailed
  diagnostics. All launches set CP-first and strict disc reads.
* 4/16/32/64/128/256 queue limit; no claim that the limit bounds actual
  latency. Other inherited research diagnostic switches are cleared.
* Save settings to C:\Nitro\nitro_pc.ini, with atomic replacement and
  previous settings backup. Reset restores UI defaults; Save or Play
  persists them. The launcher translates settings to supported CLI
  options and environment variables, not Undercover's --config parser.
* Existing game saves at C:\Nitro\nand and existing keys.txt reused.
  No original assets or game executable distributed.
* Each launch redirects stdout and stderr separately to unique files in
  C:\Nitro\logs. The launcher stays open and prevents another Play
  until that process exits. Open logs opens the directory. Nonzero
  exit status is reported when the game closes.
* Owner-local C:\Nitro\nfsnitro.ico is used for the launcher window if
  present. The already-built game icon is independent.

Alternate root/runtime directories can be passed as -Root and
-RuntimeBin to the script. Root layout otherwise matches the current
owner build. Default runtime DLL search adds C:\msys64\clang64\bin
if present; otherwise the installed PATH is retained.

## Provenance and verification limits

Adapted directly from Undercover's
research/wiicompiled_undercover/undercover_launcher.ps1 on
research/wiicompiled-undercover, blob
fdc9e90ece79e8785dec78e4deccf25ba31c0cd2. Reuses WinForms choice and
preset helpers, INI validation and atomic-save design. The pinned
WiiKit wiiboot.cpp argument parser and video.cpp key parser were
inspected against local source. No UC-specific runtime flags,
filtering, AA, VSync, LOD, motion blur, HUD, artwork, warning skipping
or gamepad remapping have been blindly copied.

Windows PowerShell/WinForms is unavailable in the Linux research
environment, so actual script parsing, UI, DLL resolution, persistence,
redirected log completion and launching remain owner-test items.
Use -DryRun first if needed. No Windows gameplay validation of this
launcher is claimed. Preserve the existing terminal launch procedure.

## Current controls and fresh builds (2026-12-07)

The older control descriptions above record the initial launcher.
See [PC input](pc-input.md), [gamepad modes](pc-gamepad.md) and
[artwork](pc-artwork.md) for the current scheme selector and limitations.
For new Windows installations the [native build wrapper](native-build.md)
now documents the exact default launcher directory layout and optional
`--audio-experiment` and `--windows-icon` arguments. Guard/buffer
settings require the experimental audio preparation; the launcher does
not patch an executable at launch. Existing owner builds are unchanged.

The control description now follows the selected keyboard profile, including
Original and Custom. The launcher explicitly sets NITRO_PC_NITRO_DIRECT
from the Nunchuk plan and clears NITRO_PC_NITRO_GESTURE, so a prior
research-terminal override cannot silently disable nitro or choose the
alternate direction. Direct developer launches retain their existing
behavior. DryRun prints the effective artwork and gesture switches and
control description without touching the INI or starting the game.
The scheme regression covers 32 plans, four profile descriptions and ten
dry runs including deliberately stale environment settings.
PowerShell execution is still required to validate these new tests.

## Simplified player launcher

The main window exposes graphics preset, output resolution, fullscreen,
internal resolution, aspect, control scheme, keyboard profile and audio
output. The four technical controls are now in Advanced settings:
frame queue limit (256), audio timing guard (on), audio buffer (20 ms)
and detailed diagnostics (off). The labels in parentheses are defaults.
The existing INI keys, allowed values and runtime argument/environment
semantics are unchanged. Existing settings are preserved, including
non-default values; OK applies advanced edits to the launcher session,
Cancel discards them, and Save settings or Play persists the complete
configuration. Restore defaults in Advanced resets only those four
fields; Reset defaults in the main window resets all settings.
No executable rebuild is required for this launcher-only update.
The WinForms layout and interactive modal behavior require Windows
owner testing; the existing launcher parse and dry-run tests remain
asset-free.

## Direct executable startup (Windows)

Rebuilding target wiiboot now produces a Windows no-argument entry
path in nitro.exe and copies the launcher scripts beside it under
launcher/. Double-clicking nitro.exe starts Windows PowerShell 5.1
using the same saved INI, validation, automatic detection, input
presets, runtime flags and logging as Play in the GUI. It waits for the
actual game process and forwards its exit code. The child game gets
explicit arguments, so it does not recurse into direct startup.
Developer CLI invocations with explicit arguments remain unchanged.
The graphical launcher remains available for changing settings.

The existing layout <root>/build-release/build/nitro.exe resolves
<root> from the executable location, not the current working
directory. The copied scripts are refreshed on CMake configuration;
pull-only launcher edits require a reconfigure to refresh that copy.

For DLLs, after building run in CLANG64:

    python tools/stage_windows_runtime.py --build C:/Nitro/build-release/build --runtime-bin C:/msys64/clang64/bin

This inspects explicit PE imports recursively using llvm-objdump and
stages missing non-system DLLs alongside the game and controller
helper, without overwriting existing files or copying system DLLs.
It does not prove that dynamically loaded drivers or optional libraries
are available. Keep all required runtime licenses with any future
distribution. If Windows reports missing DLLs before the entry point
can run, this staging step and a matching toolchain are essential.

A future owner-local portable installation can use:

    Nitro/
      nitro.exe
      nitro-pad-capture.exe
      SDL3.dll (and other required runtime DLLs)
      launcher/ (copied scripts, bindings and capture source)
      symbols.tsv
      game-data/sys/ and game-data/files/
      nitro_pc.ini (created at first successful launch)
      nand/ and logs/ (created as required)

Copy Nitro Launcher.cmd to that root to open the settings UI, if
desired. The launcher detects the flat layout and uses no MSYS2 PATH
override. Direct startup still requires Windows PowerShell and the
launcher scripts; this is not yet a single-file standalone executable
or a complete installer. Use a user-writable installation directory.
Actual Windows double-click launch, dependency staging and fresh
portable boot require owner validation.
