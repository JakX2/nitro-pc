# Day 1: original warning exit and initial movie loading

2026-12-06. Linux x86-64, pinned WiiKit, retail 31-hook translation, KPAD 0xB0 layer, CP-first experiment and strict disc diagnostic. No forced warning skip or guest state override.

## Startup evidence

Added tools/trace_startup.py. It checks generated unit digests and inserts logging at the original init routine entry and flag store, and at the warning-stage label. The generated recomp_066.cpp matched the tested diagnostic source byte-for-byte; recomp_080.cpp differed only by placement of the cstdio include and compiled successfully. The tested control executable used the original generated functions plus these equivalent logging additions and the prior graphics-queue trace. No game code or assets committed.

Multiple headless runs log the init flag set by the original fn_8022A200, followed by warning stage 5 near 21.12 guest seconds. This also happens with the original 31 hooks (no new AI interrupt hook). The flags are not synthesized. A 12-second headless DSP-debug run counted 3766 DCD10002 task-completion mails after actual AX command lists; audio was disabled at the host, so audible sound is unverified.

## Staging progression

| Probe | Result |
|---|---|
| Headless AI-hook experiment | stage 5 at 21126 ms; first missing Sound/MixMaps/MAPOUTPUTCIRCUIT.mxb |
| Mix maps supplied | stage 5 at 21114 ms; first missing Sound/NISRevData/accel_from_stop.bin |
| NIS rev files supplied | stage 5 at 21120 ms; first missing Sound/FE/FE_MB.abk |
| 31-hook control, FE bank supplied | stage 5 at 21130 ms; first missing Sound/IG_Global/cabelcar.abk |
| Additional IG banks supplied | stage 5 at 21121 ms; first missing TRACKS/L0R0.BUN |
| L0R0 bundles supplied | stage 5 at 21118 ms; first missing Movies/WideScreen/EA_Logo.vp6 |
| EA logo and bumper movies and English audio supplied | stage 5 at 21120 ms; reads EA_Logo.vp6 and EA_Logo_english.sps; timed exit 0 at 32 s; no strict missing-file error |

Last headless test: 546364 GX commands, 36738 draws, 146952 vertices, 1620 EFB copies of which 1542 frame copies, 5 draw-done, 0 texture uploads (headless). Original movie playback is not visually or audibly validated. The queue trace after the movie read reports count=limit=1, EE enabled, CP control 0x17, CP status 0x1e, and changing breakpoint/read-pointer addresses. Guest GX counters continue advancing; do not label it a proven deadlock.

Final disc audit: 89/1287 matching files, 379713277/1918772458 bytes, zero wrong-size files, 1198 absent. This is a deliberately incomplete research extract. Full asset acquisition and validation remain necessary.

## Rendering experiments and negative results

The experimental 32nd hook __AIDHandler at 0x80496270 was matched using Undercover's symbolized ELF (168 bytes, normalized instruction sequence identical). The runtime wrapper calls the original and prevents an AI block from starting during that handler. With this hook, offscreen OpenGL, 640x480 window, LP_NUM_THREADS=2, frames-ahead 4, the 35-second probe reached 514 frame copies, emitted "gx: unknown command 1C", and remained at warning stage 4. Not a controlled proof of regression from the hook alone; the additional hook is not promoted to the baseline. The 31-hook headless control progressed without it.

An independent experimental diagnostic retained FIFO writes during GP read disable if the GP link bit was still set. The rendered test with this optional behavior enabled observed zero such writes, so this hypothesis was not exercised. It reached 2306 guest EFB copies, 1810 renderer frames, 34 host presents, stage 4, timed exit 0 after 35 s. This is not a successful frontend rendering or a performance measure. No scripted input transition was recorded. Do not promote the unvalidated FIFO behavior. Continue isolating the rendered/headless scheduling discrepancy and the GX stream desync with the 31-hook baseline. Windows, actual menu interaction, gameplay and audible output remain unverified.

Reproduction: generate the 31-hook sources as before, run `python tools/trace_startup.py /private/generated /private/trace`, compile the two diagnostic replacements instead of their original translation units, relink with the existing runtime and CP-first/strict diagnostics, and run `NITRO_CP_FIRST=1 WIIKIT_STRICT_DISC=1 WIIKIT_DISCLOG=1 wiiboot /private/disc --symbols /private/generated/symbols.tsv --no-video --no-audio --watch 4 --quit-after 32`. Diagnostic logging can alter scheduling; compare with the non-instrumented baseline. No complete owner-local Windows validation yet.
