# Day 1: Windows audio timing investigation

The owner-reported Windows Release build runs at near 60 guest frame copies/s, with audible audio and occasional scratchy ticks. The supplied detailed diagnostic excerpt contains five missing AX frames at guest times 47.904, 56.647, 58.999, 60.066, 64.871 seconds. AI raise and acknowledgement ages are almost identical (~50–52 ms); last AX command-list ages ~55–57 ms; DSP control 0x0910, no pending CPU mails. Eight SDL queue samples range 6.9–31.4 ms (mean 15.1 ms), against a 20 ms target. The runtime has a 50 ms timeout for fresh AX frames. The original handler at 0x80496270 acknowledges the AI interrupt before checking its callback-busy flag, making reentry a plausible but unproven cause. A larger host queue cannot regenerate skipped guest audio.

## Optional incremental experiment

tools/prepare_audio_experiment.py checks normalized source digests for the tested retail 31-hook generated hooks.cpp, recomp_141.cpp and pinned WiiKit audio.cpp. It adds an optional wrapper for __AIDHandler using WiiKit's existing guard, preserves the original implementation, backs up the two generated sources, and writes a private audio.cpp replacement with a configurable queue target. The CMake extra layer accepts that replacement if present. No original game bytes committed. Defaults remain guard off and target 20 ms; the buffer range is 20–80 ms, max queue unchanged at 100 ms. Set NITRO_AID_GUARD=1 to activate the guard; set NITRO_AUDIO_BUFFER_MS=60 for the separate larger-buffer experiment. The target change does not change the device buffer or DSP resampler.

Linux incremental build with real SDL3, Clang 17 and CMake/Ninja completed (two translated objects, runtime audio object and relinks). Three concurrent 8-second headless smoke tests with SDL dummy audio, partial disc, separate NANDs and CP-first completed exit 0. Default: 449 frame copies, 8 missing-AX reports; guard off/60 ms: 457 copies, 1 missing-AX report, at least one dropped block; guard on/20 ms: 453 copies, 1 missing-AX report, at least one dropped block. These short concurrent tests are confounded by host load and dummy audio, not evidence of audible improvement or a reliable comparative benchmark. Both wrapper symbols linked; runtime configuration messages confirmed. Reapplying preparation to an already patched build was rejected. Windows, actual guard effectiveness, in-race sound and latency remain unverified.

## Windows test using existing Release build

From the same repository checkout and CLANG64 shell used for the successful build, stop the game, then:

    git pull
    # Preserve the old working executable before rebuilding; its name may predate the rename.
    if [ -f /c/Nitro/build-release/build/nitro.exe ]; then
        cp -n /c/Nitro/build-release/build/nitro.exe /c/Nitro/build-release/build/wiiboot-baseline.exe
    else
        cp -n /c/Nitro/build-release/build/wiiboot.exe /c/Nitro/build-release/build/wiiboot-baseline.exe
    fi
    python tools/prepare_audio_experiment.py --generated C:/Nitro/build-release/generated --patches C:/Nitro/build-release/patches --wiikit C:/Nitro/wiikit
    cmake --build /c/Nitro/build-release/build --target wiiboot --parallel 8

Launch the newly built nitro.exe (CMake target wiiboot). Use the same disc, NAND, resolution and frame queue as the prior successful run. First test guard on at the default 20 ms buffer; then separately test guard off with 60 ms. Keep WIIKIT_AUDIODBG=1. Compare audible symptoms and counts of detailed 'a block without its AX frame', queue and dropped blocks. If either regresses, use wiiboot-baseline.exe. Preserve the baseline; do not lower the graphics queue or change DSP coefficients at the same time. To restore private sources, copy the two files from generated/.nitro-audio-originals back to generated, remove only the experimental patches/audio.cpp, and rebuild. The baseline exe can run without restoring source files.

## Offline log comparison

The asset-free Python tool `tools/audio_log_summary.py` recognizes the
actual pinned WiiKit hw.cpp and audio.cpp diagnostic formats, including
the optional Nitro audio configuration marker. It reads logs locally and
never modifies the audio settings, the executable or save data.

    python tools/audio_log_summary.py baseline.stderr.log guard.stderr.log buffer.stderr.log

Collect one stderr file per session, with detailed audio diagnostics
enabled and the same route, duration, resolution and frame queue. The JSON
report separates guest AX misses (guest mixing/interrupt timing), host
stream underruns, host queue-overflow drops, queue samples, resampler
speed and AI/command-list ages. Cumulative guest/host counters are
reported only periodically, so their maxima are lower bounds, not exact
totals; detailed AX lines can improve the bound without double-counting.
No matching log lines or no queue samples are not proof of clean audio.
Do not concatenate sessions. This diagnostic tool is not an audio fix.

Run the five synthetic parser tests with:

    python -m unittest discover -s tools -p test_audio_log_summary.py -v

## AI DMA stop/restart deadline

The exact pinned WiiKit hw.cpp keeps ai_wait_from across AI DMA disable
and enable. If a session is stopped while waiting for its AX frame, a
later session can inherit an expired wait timestamp and give up on the
next due block without its normal patience interval. The CMake runtime
layer now resets that timestamp on actual enable-bit transitions only.
It preserves the original immediate first block, register writes,
interrupts, steady-state pacing, 50 ms wait budget and repeated
same-state writes. It is applied to the existing private CP-first hw.cpp
at configuration time; no regeneration of guest code or audio patch is
required.

Asset-free CI compiles the full patched pinned hw.cpp and exercises
the exact transformed DMA write body against isolated hardware-call
stubs. This does not establish that the previously reported Windows
scratchy ticks were triggered by DMA restarts or that the change solves
the steady-state AX misses. A real Windows race and transition test is
still necessary.
