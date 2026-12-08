# Windows installer: owner-local preview

The owner has confirmed direct startup of nitro.exe after staging its
runtime DLLs. The installer uses that same native executable, portable
layout, launcher settings and input profiles. It is not a new game build.

## Requirements

- Windows 10/11 x64, existing working native Nitro build.
- Inno Setup 6.3 or later (https://jrsoftware.org/isinfo.php).
- Python 3.9+ and the MSYS2 CLANG64 toolchain on the **build machine**.
- Official Windows x64 CPython 3.12 for building the standalone disc
  extractor once (not required on players' PCs).
- A complete owner-extracted North American retail R7XE69 Wii disc is
  required for playing, but **not** for building the installer.
- Close Nitro before staging or installing.

## Build your private installer

Build the image extractor once, using official Windows x64 CPython 3.12.
The following commands work from CLANG64 with the Windows Python launcher
installed (install Python 3.12 from python.org if py.exe -3.12 is absent):

    cd ~/nitro-pc
    git pull --ff-only
    py.exe -3.12 -m venv C:/Nitro/extractor-venv
    /c/Nitro/extractor-venv/Scripts/python.exe -m pip install -r tools/disc-import-requirements.txt
    /c/Nitro/extractor-venv/Scripts/python.exe tools/build_disc_importer.py --wiikit C:/Nitro/wiikit --output C:/Nitro/disc-importer

The pinned WiiKit checkout must have no tracked modifications. The
helper is frozen with PyInstaller, accelerated AES and Zstandard.
It performs an executable self-test and collects dependency notices.
No disc image or game files are used in this build. If the output
directory already exists, choose another and pass the new helper
location to the installer builder with --extractor PATH.

Then in the existing CLANG64 shell:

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
and optional desktop shortcuts for both Nitro PC and Nitro Settings.
Select the desktop shortcuts task during setup to create both. The Settings shortcut opens the
existing graphical launcher. The Play shortcut runs nitro.exe directly.

The payload includes the native game and controller helper, standalone
nitro-disc-import.exe with dependency notices, recursively resolved staged
non-system DLLs, generated symbols.tsv, allowlisted launcher files and
GAME-DATA.txt. Both staging and the installer itself use file allowlists;
no retail disc files, fonts, loose icons, saves, INIs, logs, custom maps,
generated C++ or unrelated DLLs are intentionally packaged.

Setup's default post-install action opens the import wizard. Choose a
user-owned R7XE69 disc image (.rvz, .iso, .wbfs or .wia), or choose an
already-extracted folder. The same wizard opens when double-clicking
nitro.exe or pressing Play with empty game-data, and is available via
the Import game data button.

The standalone extractor reads the supplied image locally using the
pinned WiiKit reader. It checks the disc ID, DOL hash, FST bounds, file
paths and declared sizes before extracting only the five system files, Wii partition ticket/TMD, disc header/region
and FST file tree. The C# importer validates the resulting tree and
atomically publishes it after success. Both paths show progress and
refuse to overwrite nonempty game-data. No original image is modified,
and no ISO conversion intermediate or separate second full copy is
needed. Users may still manually copy sys/ and files/ instead.

No Python installation, Dolphin, internet connection or compiler is
required on the player machine for extraction. Supported container
extensions are implemented, but actual retail RVZ/ISO/WBFS/WIA extraction
and the exact compatibility of individual compressed image variants
require owner testing. Split WBFS files are not explicitly supported.
No game assets are bundled or downloaded.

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
3. Confirm game-data is initially empty. Use the setup import wizard with
   a user-owned RVZ or ISO, then launch directly.
   Open Nitro Settings, select a profile, save and double-click Play.
4. Complete a race, close the game, confirm saved settings and progress.
5. Install the same setup again; verify settings and saves survive.
6. Uninstall; verify game files/shortcuts are removed but user data remains.
7. Test on a clean Windows PC or VM with a suitable GPU driver and no
   MSYS2/Python; verify graphics, audio and input.

CI uses synthetic fixtures for payload construction and an actual Inno
Setup install/update/uninstall cycle. Retail binaries and assets are
not present in CI. The owner confirmed the corrected installer, direct startup and both
desktop shortcuts. Clean-machine gameplay and every disc-image variant
are not yet verified.

The extractor's bundled dependency notices are collected from installed
package metadata and CPython. Review licenses for all distributed code
and native libraries before publishing. The precompiled game executable
and symbol table remain game-derived; the installer does not perform
local native recompilation.

## Repair an installation made by the first disc-image importer

The initial importer omitted root ticket.bin and tmd.bin, which WiiKit
ios_init requires (ticket exactly 0x2a4 bytes; TMD at least 0x1e4).
The corrected extractor and folder importer preserve these files, and
the launcher rejects incomplete data before starting the game.

If the previously imported game is otherwise complete, close Nitro and
copy ticket.bin and tmd.bin from your own known-working extraction of
the **same retail disc** into the installed game-data root (not sys/).
For example, in the owner's CLANG64 environment:

    cp -n "/c/Nitro/nitro unpacked/ticket.bin" "/c/Nitro/nitro unpacked/tmd.bin" "/c/Users/Dav/Desktop/Nitro PC/game-data/"

Use your actual installation/source paths. Optional disc/header.bin and
disc/region.bin may be copied from that same extraction if present.
Do not download metadata or overwrite a different game's files.
The existing installer will not reimport a nonempty directory. To
reimport instead, rename game-data to a backup, rebuild the extractor
into a new output directory and build a new installer with --extractor
pointing to the new helper. This fix does not require recompiling Nitro.
No original disc metadata is included in the installer payload.
