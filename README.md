# Need for Speed: Nitro — Native PC

Experimental native Windows x64 port of the retail Wii edition using WiiKit static recompilation. This is a development preview, not a finished release or a Wii emulator frontend. The game runs on Windows in the owner's testing; the owner has reported playable gameplay, audible audio and near-60 guest frame copies/s in an earlier build. This is not a universal performance guarantee.

## Preview status (2026-12-08)

- Native retail translation: 35,135 entries and 31 SDK hooks in the baseline, with a successful Linux x86-64 build.
- Windows frontend, gameplay and audio reported working by the owner. Earlier builds had occasional audio ticks; no further audio tuning is planned without a reproduced issue.
- Windows launcher, resolution/internal scale, fullscreen, audio and input configuration.
- Fixed Arrows/WASD and Xbox/PS4 profiles; custom keyboard and controller mappings with physical press-to-bind; automatic startup detection. Experimental mixed keyboard/controller and all-controller local multiplayer profiles with independent controller mappings per guest slot. These have asset-free regression coverage; keyboard and DualShock 4 single-player races have been owner-tested; the owner also confirmed mixed keyboard/controller local multiplayer works, with approximately 30 FPS and occasional stutter in a tested split-screen session.
- PC startup warning suppression and HOME filtering; optional original behavior in direct developer launches.
- Procedural replacement controller illustrations and button glyphs for fixed and custom profiles, plus selected English prompts. The earlier GLOBALB implementation passed isolated private-archive validation for raw and JDLZ routes; later artwork changes require Windows visual testing. Multiplayer retains original shared artwork.

No claims of complete compatibility, arbitrary dynamic control prompts, physical Wii motion support, or finished multiplayer support. All-controller multiplayer and additional hardware configurations remain to be tested.

## Build and launch

Use your own legally obtained and extracted retail Wii game data. Original game assets, executables and generated translations are not distributed here. The April 9 2009 prototype is a research reference, not a binary-compatible substitute.

Follow [native build instructions](docs/native-build.md) for the pinned WiiKit revision and toolchain. The one-command wrapper supports an optional fingerprint-checked audio experiment and a local Windows icon. For the default launcher layout on Windows, use the MSYS2 CLANG64 shell and a **new** work directory:

```sh
python tools/build_native.py --disc "C:/Nitro/nitro unpacked" --wiikit C:/Nitro/wiikit --work C:/Nitro/build-release --config Release --audio-experiment --jobs 8
```

This command is a documented layout, not a newly verified end-to-end Windows build. Do not overwrite an existing working build; see the incremental rebuild instructions in the linked docs. Add `--windows-icon C:/Nitro/nfsnitro.ico` only if you have the local icon. Omit `--audio-experiment` for the unmodified audio baseline; launcher guard/buffer controls will not affect that baseline.

Run `Nitro Launcher.cmd` from the repository after building. See [launcher](docs/launcher.md), [keyboard controls](docs/pc-input.md), [gamepad controls](docs/pc-gamepad.md), [PC artwork](docs/pc-artwork.md) and [startup behavior](docs/pc-startup-home.md). For audio diagnostics see [Windows audio timing](docs/day1-windows-audio.md).

## Windows installer (owner-local preview)

Direct `nitro.exe` startup with staged DLLs has been confirmed by the owner. See [installer preparation](docs/installer.md) to create an asset-free private Windows binary installer from your working native build. The installer imports a user-owned RVZ, ISO, WBFS, WIA or extracted retail folder locally. The owner confirmed installation, gameplay and desktop shortcuts after fixing required partition metadata; not every image format or clean Windows machine has been tested.  the generated executable remains game-derived and is not cleared for redistribution. No installer binaries or retail game files are published here.

## Release readiness

The v0.1.0-preview release is a source-only experimental snapshot. See [release notes](docs/v0.1.0-preview.md) and the [Windows release validation checklist](docs/release-validation.md). Automated checks validate source-level and asset-free behavior, not end-to-end Windows gameplay. No proprietary game executable, original game files or installer binary is attached. Build locally using your own retail disc.

## Research and validation

- [Reconnaissance](docs/reconnaissance.md) and [first translation](docs/first-translation.md)
- [First runtime](docs/first-runtime.md), [native main menu](docs/day1-main-menu.md) and [race loading](docs/day1-race-loading.md)
- Asset-free build wrapper orchestration tests: `python -m unittest discover -s tools -p test_build_native.py -v`

The orchestration tests use synthetic files and mocked subprocess stages. They do not execute the translator, CMake, or game. Private archive and runtime tests are described in the relevant research notes.
