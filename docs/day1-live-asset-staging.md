# Day 1: live asset staging during race loading

2026-12-06. Retail 31-hook CMake Linux x86-64 build, KPAD 0xB0, CP-first, strict disc reads, SDL offscreen llvmpipe, no host audio and 256-frame queue. Private NAND copies, no modifications to original guest code.

## Race 7 control
The original strict-reader executable passed the previous race asset stops but requested a different soundtrack entry, Sound/PFData/AlltheCash/nsf_sing.mpf, and exited 1 because it was not staged. Previous run had requested FightSmashWin. This demonstrates variable soundtrack selection between these tests; it does not establish the PRNG mechanism. Last periodic report: 8388635 GX commands, 186715 draws, 4480 EFB copies (3570 frames), 56 draw-done, 539 texture uploads.

## Optional asset-wait diagnostic
tools/wait_disc.py validates the generated strict disc source digest, and adds a bounded host-side wait only when strict mode encounters a failed open and NITRO_DISC_WAIT_SECONDS is an integer 1..120. During that wait, retry every 100 ms and accept only a file of the original FST size. Original seek/read validation still applies. Use stage_assets.py to publish complete owner-supplied files atomically. No fabricated file contents, guest state edits, or remote file fetching in the game runtime. Existing files are handled as before. This blocks the calling host thread and may change guest scheduling, so use it only in research probes, never as a gameplay default. It does not replace full disc validation.

The optional disc.cpp replacement compiled and linked through CMake in two incremental steps. Original executable retained as control. Five equivalent isolated Linux harness checks passed: disabled missing-file failure, bounded timeout, rejection of a partial file followed by acceptance of an atomic complete transfer, pre-existing complete file, invalid 121-second setting rejected. The committed test wrapper packages those checks; its exact full invocation has not been independently repeated.

## Race 8: same-process loading across missing assets
With NITRO_DISC_WAIT_SECONDS=100, scripted A-button input every three seconds after 30s, --quit-after 295, and an external 310s timeout, the native rendered run reached the Botafogo Beach Circuit Race loading screen. It paused on a third soundtrack entry, YeahYeah/nsf_sing.mpf. Staging the authentic files while the process was running allowed 11 missing reads to resume:
- YeahYeah nsf_sing.mpf and nsf_wii.mpf
- SWTN_CAR_00_MB.abk, SWTN_CAR_48_MB.abk, SWTN_CAR_49_MB.abk
- acar_000_porsche_cayenne_m5r8s4-exhaust-player.tmx
- mcorvet2010.abk
- MMUSTANG2010 geometry and textures
- MR8 geometry and textures

The game additionally read its original transmission, shifting, turbo, nitrous and skid banks. The timed stop returned 0 at approximately 295 seconds while waiting for MGALLARDO/GEOMETRY.BIN; no completed race. Last captured frame (4080) is the original loading screen, not an in-race image. Final counters: 9017833 GX commands, 219241 draws, 1802187 vertices, 73056 display lists, 5460 EFB copies (4136 frames), 95 draw-done, 650 texture uploads, 4136 renderer frames, 4142 presents. These are aggregate startup counters, not performance or racing evidence. Queue peak 505 frames, largest batch 317, 29157 deferred submissions. Actual audible audio remains unverified.

Both Gallardo files were staged after the run. Final FST audit: 437/1287 matching paths/sizes, 719928412/1918772458 bytes, zero wrong-size files, 850 absent. 96 files added since the preceding report. Includes all 16 shifting banks, 32 turbo banks, English streams, NIS streams, two soundtrack groups, engine banks and additional opponent geometry/textures. Not every staged asset has been read. The user's complete extracted game remains in Drive; this is only the subset transferred into the analysis environment.

## Reproduction
Generate strict disc source from the pinned WiiKit runtime, then generate the optional wait source:

    python tools/strict_disc.py PRIVATE_WIIKIT/runtime/disc.cpp PRIVATE/strict.cpp
    python tools/wait_disc.py PRIVATE/strict.cpp PRIVATE/patches/disc.cpp
    python tools/test_wait_disc.py PRIVATE_WIIKIT

Build using the existing CMake extra layer. Set WIIKIT_STRICT_DISC=1 and NITRO_DISC_WAIT_SECONDS=100 only for a bounded staging probe. Keep the original strict build for control. No original binaries, game assets, captures or generated game code committed. Next: batch opponent and traffic geometry and test with all available race dependencies; capture a first 3D race frame before claiming gameplay. Windows and low-latency operation remain unverified.
