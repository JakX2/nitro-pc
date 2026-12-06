# Day 1: interactive main menu and native CMake build

2026-12-06. Retail Wii DOL R7XE69; pinned WiiKit; 31 SDK hooks; KPAD 0xB0; optional CP-first and strict disc diagnostics. Linux x86-64, Clang 17, SDL3 from source, offscreen OpenGL 4.5 software renderer, native EFB scale, no host audio. The private screenshots were inspected; no screenshots, original game files, generated translation or NAND data committed.

## Full native build

The previously configured Debug CMake build completed all 173 remaining Ninja steps (163 translated units, generated tables, runtime core, boot/layer, library and executable links) with exit 0. The previously built 13 hardware runtime objects were retained. Output wiiboot: 81,712,960 bytes; links real libSDL3.so.0. No generated game function instrumentation or custom wpad trace in this CMake-built executable.

Independent headless smoke test with fresh private NAND: 9 seconds, exit 0, original entry 0x800062F0, 114521 GX commands, 3619 draws, 522 frame copies, 2 draw-done. Audio disabled.

## Asset and frontend progress

The manually linked diagnostic control progressed through main-menu preloading:
- Added 28 remaining main-menu bundles after strict missing M04_Extras.bin; next stop Credits/NA_ENGLISH.TXT.
- Added credits; next stop dat.bin.
- Added original root metadata, license management and initial career resources; rendered the street-racing safety notice, then strict stop PartyMode/PartyMode.bin.
- Staged all 32 Party Mode files (243/1287 matching paths/sizes at that point).

Rendered the CMake-produced executable with the expanded extract and an isolated copy of the previous private NAND. Actual screenshot sequence:
- renderer frame 2640: original main menu, Arcade highlighted (Career, Showroom, Options and Extras visible).
- 3000: Arcade player sign-in.
- 3120: player ready.
- 3240: track selection transition.
- 3360: Select Car Class.
- 3480: Select Car, Audi TT RS Coupé.
Repeated scripted A presses progressed through the original UI. No synthesized menu state, forced title skip, or replacement renderer.

The run then stopped at the strict missing GLOBAL/InGameA.bun. Last periodic report before failure: 7726653 GX commands, 165908 draws, 1430096 vertices, 65101 display lists, 3500 EFB copies (3422 frame copies), 17 draw-done, 528 texture uploads. These are execution counters, not performance or racing results. 13 in-game, HUD and post-race files including InGameA.bun have now been staged, not yet tested. Final audit: 256/1287 files, 489749016/1918772458 bytes, zero wrong sizes, 1031 missing. Audit is name/size only.

## Reproduction

CMake-produced executable, with real resources and existing test profile, from the research directory:

    SDL_VIDEODRIVER=offscreen EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2 NITRO_CP_FIRST=1 WIIKIT_STRICT_DISC=1 WIIKIT_DISCLOG=1 NITRO_QUEUE_DIAG=1 WIIKIT_PAD='30:A 33:A 36:A 39:A 42:A 45:A 48:A 51:A 54:A 57:A 60:A 63:A 66:A 69:A 72:A 75:A 78:A 81:A 84:A 87:A 90:A' wiiboot /private/disc --nand /private/render-nand --symbols /private/generated/symbols.tsv --no-audio --scale 1 --window 320x240 --frames-ahead 256 --watch 10 --dump /private/frames --dump-every 120 --quit-after 95

256-frame queue remains a diagnostic workaround; not acceptable as a normal gameplay default. The current CP-first experiment remains optional and not proven hardware-accurate. Main menu and Arcade selection are confirmed on Linux; complete profile reload, other controls, car rendering in a race, audible sound, Windows and frame pacing are unverified.

New tools/build_native.py packages the existing disc audit, digest-checked patch generation, discovery, translation report validation, configure and compile commands. CLI help and refusal of partial extract without the explicit research flag tested locally; full standalone wrapper generation/build invocation not yet tested. The individual manual CMake build sequence and resulting executable have passed. Next gate: build on Windows with full owner-local data and run a race-loading trace.
