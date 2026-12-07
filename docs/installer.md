# Windows installer: owner-local preview

The owner has confirmed direct startup of nitro.exe after staging its
runtime DLLs. The installer uses that same native executable, portable
layout, launcher settings and input profiles. It is not a new game build.

## Requirements

- Windows 10/11 x64, existing working native Nitro build.
- Inno Setup 6.3 or later (https://jrsoftware.org/isinfo.php).
- Python 3.9+ and the MSYS2 CLANG64 toolchain on the **build machine**.
- A complete owner-extracted North American retail R7XE69 Wii disc is
  required for playing, but **not** for building the installer.
- Close Nitro before staging or installing.

## Build your private installer

In the existing CLANG64 shell:

    cd ~/nitro-pc
    git pull --ff-only
    cmake -S /c/Nitro/build-release/generated -B /c/Nitro/build-release/build
    cmake --build /c/Nitro/build-release/build --target wiiboot --parallel 8
    python tools/stage_windows_runtime.py --build C:/Nitro/build-release/build --runtime-bin C:/msys64/clang64/bin
    python tools/build_installer.py --root C:/Nitro --payload C:/Nitro/installer-payload --output C:/Nitro/installer-output

Use new payload/output directories outside the checkout on every build.
For subsequent builds use different names (e.g. installer-payload-v2).
To only prepare a portable folder, append --prepare-only; no Inno Setup
compiler is needed for that mode. To select a nonstandard Inno Setup
installation, append --iscc "C:/path/to/ISCC.exe".

The compiler creates C:/Nitro/installer-output/Nitro-PC-Preview-Setup.exe.
It is an unsigned **asset-free, private owner-local binary installer**.
No original disc assets, Wii fonts or separate game artwork are copied.
The executable still contains translated game code (and may contain an
owner-embedded icon), and symbols are generated from the game. Excluding
assets does not establish redistribution permission. Do not distribute
this binary without resolving those rights and dependency licenses.
A source-only/local-recompilation distribution is the conservative route.

## Install and test

Run Setup from Explorer. The default destination is
%LOCALAPPDATA%/Programs/Nitro PC; it installs for the current Windows user
without elevation. Choose a user-writable directory, distinct from your
developer build. Setup provides Start menu Play and Settings shortcuts
and an optional desktop shortcut. The Settings shortcut opens the
existing graphical launcher. The Play shortcut runs nitro.exe directly.

The payload includes the two executables, recursively resolved staged
non-system DLLs, generated symbols.tsv, allowlisted launcher files and
GAME-DATA.txt. Both staging and the installer itself use file allowlists;
no retail disc files, fonts, loose icons, saves, INIs, logs, custom maps,
generated C++ or unrelated DLLs are intentionally packaged.

Before playing, copy your own extracted disc's sys and files folders
into the installed game-data directory, as described in GAME-DATA.txt.
The launcher checks the required files and supported DOL hash on Play.
No retail content is downloaded. The installed game-data folder and
user-supplied files remain on uninstall.

First launch uses the existing runtime defaults and the Arrows keyboard
preset. Select PS4/Xbox/automatic mode in Nitro Settings if preferred.
The target machine should not need MSYS2 or Python. Windows PowerShell
5.1, supported GPU drivers and OpenGL 4.5 remain required. Explicit
PE imports are checked, not every possible dynamically loaded library.

## Saves and updates

A new installation does not migrate the developer build's saved progress.
To migrate, close both game instances and separately back up/copy your
nand directory and desired INI/custom binding files from C:/Nitro to
the new installed directory. Do not overwrite another player's data.
Keep a backup before updating.

Updates install to the same directory and keep game-created saves,
settings, custom maps, logs and shader caches. Uninstall removes
installed files and shortcuts, not those runtime-created files.
The remaining user data can be removed manually after backing it up.
The installer does not intentionally delete existing saves. Close the
game before running setup; do not force-close an active race.

## Validation checklist

1. Build the installer and install to a fresh path containing spaces.
2. Launch from Explorer and Start menu, without a CLANG64 terminal.
3. Confirm game-data is empty, then supply your own extracted disc.
   Open Nitro Settings, select a profile, save and double-click Play.
4. Complete a race, close the game, confirm saved settings and progress.
5. Install the same setup again; verify settings and saves survive.
6. Uninstall; verify game files/shortcuts are removed but user data remains.
7. Test on a clean Windows PC or VM with a suitable GPU driver and no
   MSYS2/Python; verify graphics, audio and input.

CI uses synthetic fixtures for payload construction and an actual Inno
Setup install/update/uninstall cycle. Retail binaries and assets are
not present in CI. The private installer and clean-machine gameplay
are not yet verified.
