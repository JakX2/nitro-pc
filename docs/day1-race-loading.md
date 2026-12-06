# Day 1: selected race loading and audio bank reconnaissance

2026-12-06. Retained the previously verified CMake-produced Linux x86-64 executable, 31 SDK hooks, KPAD 0xB0, CP-first, strict disc reads, SDL offscreen llvmpipe, no host audio and 256-frame queue. Separate copies of the prior test NAND were used. No new runtime or guest changes.

## Arcade race loading

- Race probe 1: original main menu and car selection reproduced. New reads of GLOBAL/InGameA.bun, InGameHUD1P.bun and InGameB.lzc passed the prior missing-file stop. Strict reader then stopped on TRACKS/L26R0.BUN.
- Staged all four original CARS/MAUDITT files, both shared wheel geometry files, and the complete six-file L26R0 group (BUN, HOT, streaming BUN, minimap and two zero-length original files). Exact names and sizes checked against FST.
- Race probe 2: with those files, a 120-second rendered run reached the Rio de Janeiro/Botafogo Beach track-selection screen, but ended during the transition before issuing the selected-track read. Final report: 3940 EFB copies (3856 frames), 179878 draws, 557 texture uploads, 3765 renderer frames, 3605 presents. Queue peak 687 frames, peak batch 463, 37816 deferrals. This is not a controlled FPS measurement.
- Race probe 3: extended the existing A-button script to 180 seconds (3-second interval, starting at 30 seconds). Reproduced the Rio selection screen, then the original game read GLOBAL/InGameA.bun, InGameHUD1P.bun, InGameB.lzc, TRACKS/L26R0.BUN and TRACKS/L26R0.HOT. Strict mode then exited 1 on missing TRACKS/PrecullerBooBooScript.hoo. Last periodic report before stop: 8780141 GX commands, 177810 draws, 1649227 vertices, 74867 display lists, 3860 EFB copies (3776 frames), 17 draw-done, 623 texture uploads. These are execution counters, not a race rendering milestone.
- Staged the authentic 1060-byte PrecullerBooBooScript.hoo after the stop. This file and the subsequently requested resources have not yet been tested. Final FST audit: 269/1287 matching paths/sizes, 547523980/1918772458 bytes, zero wrong-size files, 1018 absent. No content hash validation against independent disc images.

The retail CONFIG.TXT advertises frontend skip and smoke-test options, but a raw DOL substring census found zero occurrences of UseThisConfigFile, SkipFE:, SkipFETrackNumber, SkipFERaceID, SkipFEAutoRaceTest, SkipFEPlayerCar and StartSmokeTest, and one CONFIG.TXT. This is not proof of absent functionality; no configuration bypass was attempted.

## Audio bank comparison with Undercover

Added tools/audit_audio_banks.py, a read-only structural diagnostic. All 18 staged ABKC files passed its header, class-target and fixup-table extent checks: four version 0x01010202 banks and fourteen version 0x01010300 banks, 63 class target regions, zero function fixups and zero regions containing a standard big-endian PowerPC blr word. The first target bytes in the FE and environment bank examples resemble structured data rather than Undercover's straight-line native PPC callbacks. The original Undercover AEMS offline tool only recognizes the former version and requires actual validated PowerPC callbacks; do not reuse it unmodified. These findings do not establish the Nitro audio bytecode/interpreter semantics or guarantee other banks are the same. Tested the audit on the 18 originals and four malformed inputs (truncated header, truncated file, bad magic, unrecognized version); all four rejected. No raw game bytes committed.

Next: repeat strict rendered race loading after staging the preculler script, obtain remaining requested original assets, and establish first 3D race rendering before claiming playable racing. The 256-frame workaround remains high latency, Windows remains untested and audible sound is unverified.
