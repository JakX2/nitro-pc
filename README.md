# Need for Speed: Nitro — Native PC

Experimental Windows x64 static recompilation of the Wii edition. Status: retail static translation (35,135 entries; 31 SDK hooks), full native Linux x86-64 CMake build, original interactive main menu and Arcade car selection demonstrated. Race loading, Windows execution, audible output and practical frame pacing remain unverified.

## Target
The retail Wii executable is the primary target. The April 9 2009 prototype is a research reference, not a binary-compatible substitute. Supply your own extracted game data privately; no original game assets, executables or generated translations belong in this repository.

## Toolchain
Reuse the game-agnostic WiiKit toolchain from the Undercover project, initially at commit `a60fb598e1e1482be8e674187b088bc5a81cd4f4`. Unlike Undercover's symbolized ELF path, Nitro currently has only DOLs. The pinned WiiKit README explicitly supports stripped DOL function discovery and signature-derived names. No synthetic ELF or invented symbol names are required.

## First milestones
1. Validate DOL identity and section ranges; inventory the filesystem.
2. Discover function entries and identify SDK/library routines using verified signatures; compare against Undercover and the prototype.
3. Translate retail DOL with WiiKit; record coverage and unresolved targets.
4. Link a native executable, then execute startup with trace diagnostics.
5. Establish frontend, first playable race, audio and input, then optimize.

See `docs/reconnaissance.md` and `tools/inspect_dol.py` for the first research baseline, and [the first translation and linkcheck report](docs/first-translation.md) for reproduction commands and remaining gaps.

First headless runtime probe: [report and hook evidence](docs/first-runtime.md).

Latest milestone: [native CMake build and Arcade menu](docs/day1-main-menu.md). [Owner-local build instructions](docs/native-build.md) and [one-command wrapper](tools/build_native.py).
