# Day 1: selected race HUD, minimap and vehicle loading

2026-12-06. Same previously verified CMake-produced Linux x86-64 executable, 31 SDK hooks, KPAD 0xB0, optional CP-first, strict disc reads, SDL offscreen llvmpipe, no host audio and 256-frame queue. Three separate copies of the test NAND. No changes to guest logic or native runtime.

## Rendered probes

- Race 4: previous preculler missing-file stop passed. Read original L26R0 BUN/HOT, PrecullerBooBooScript.hoo, ENV_COMMON_MB.abk, ENV_COMMON_MB_STRM.abk and AST, ROADNOISE_00_MB.abk. Exit 1 on missing Sound/IG_Global/SIREN_Cairo.abk. Last periodic report 3574 EFB copies (3478 frames), 169024 draws, 647 texture uploads.
- Race 5: passed Cairo siren read. Exit 1 on missing Sound/Splicer/Collisions.bnk. Last periodic report 3629 EFB copies (3527 frames), 176939 draws, 587 texture uploads.
- Race 6: passed collision and whoosh banks, environmental and police banks, mix-map DYN, STREAML26R0.BUN, HUDTEXRACE.BIN, L26R0/MINI_MAP.bin, CARS/MAUDITT/GEOMETRY.BIN and TEXTURES.BIN. Exit 1 on missing Sound/PFData/FightSmashWin/nsf_sing.mpf. Last periodic report 8966133 GX commands, 186772 draws, 1676493 vertices, 75872 display lists, 4215 EFB copies (3633 frames), 43 draw-done, 610 texture uploads. These are execution counters, not racing FPS. No 3D race frame or playable driving confirmed.

The four authentic FightSmashWin MPF/MUS resources have been staged after this final stop. Not yet retested. Final FST audit: 341/1287 matching paths/sizes, 629996356/1918772458 bytes, zero wrong-size files, 946 absent. 72 additional files since the preceding report: complete IG_Global group, Audi engine audio and shared engine banks, two Splicer banks, nitrous/skid banks, all 23 NIS cinematic resources, and four music files. Assets staged in the same private extract while the respective probes ran; not all staged resources were read.

## Asset staging tool

tools/stage_assets.py indexes original FST path/name/size; handles connector-added .bin suffix; refuses ambiguous names even if one candidate is already present; explicit --dest disambiguates. Existing identical bytes are left untouched; different bytes never overwritten. New files are copied to a temporary file, SHA-256 verified against the transfer, and published by exclusive hardlink. This requires hardlink support in the destination filesystem. No independent retail-content hash guarantee; provenance is the supplied original Drive file. Five synthetic tests passed (suffix, ambiguity, size, existing collision, zero-length file). Actual test on previously staged preculler and Cairo siren verified identical source/destination hashes; subsequently used to stage the Splicer, skid, NIS and music groups. Run python tools/stage_assets.py PRIVATE_DISC TRANSFER_FILE [MORE_FILES] or use --dry-run. For colliding basename/size, specify --dest EXACT/FST/PATH for a single source. No game files committed.

## Audio inventory

Expanded audit: 49 banks passed existing structural validation, 135 class target regions, zero function fixups and zero regions containing a standard PPC blr instruction word. Versions 0x01010202 (17) and 0x01010300 (32). One bank rejected by the existing parser: Nitrous_01_MB.abk uses version 0x01010201, length 122452 matching its header, two classes, class extent 0x1280 and first record 0x5c. No conclusion that it is corrupted. Do not extend version support without validating layout. Audible output remains unverified.

Next: repeat strict rendered race loading with the newly staged soundtrack resources. Full asset tree, Windows execution and a practical low-latency renderer queue remain outstanding.
