# Day 1: native title screen, input trace and renderer queue pressure

2026-12-06. Retail 31-hook WiiKit control, Nitro KPAD 0xB0, CP-first workaround, strict disc reads. Linux x86-64, SDL offscreen, llvmpipe OpenGL 4.5, native EFB scale 1, 320x240 host window, no host audio. The private title screen and movie screenshots were inspected; they are not included in Git.

## Rendered milestones

The original Wii safety screen exits naturally, the actual EA logo animation and autosave warning render, and the original Nitro title screen displays "Press the A Button to continue". No warning bypass, video replacement, game state injection, or emulator frontend used. A scripted controller run logged four complete A press/release pairs and a fifth press (0x0800, channel 0, original caller 0x80220D88, 0xB0-byte sample). Following this input, original code requested NFSTutorialMovie.vp6; strict mode correctly terminated because it was missing. This demonstrates host input delivery and title progression, not complete menu navigation, controller coverage or gameplay. The authentic tutorial VP6 and English SPS have since been staged, but not tested beyond this point.

## Backpressure experiment

| Run | Host queue limit | Duration | Warning stage | Renderer frames | Presents | Outcome |
|---|---:|---:|---:|---:|---:|---|
| fresh control, LP_NUM_THREADS=1 | 4 | 35s | 4 | 917 | 20 | timed exit |
| enlarged queue, LP_NUM_THREADS=2 | 256 | 35s | 5 | 1515 | 1224 | EA movie reads, 108 texture uploads |
| repeat, LP_NUM_THREADS=2, frame captures | 256 | 36s | 5 | 1691 | 1584 | captured EA animation and autosave warning |
| diagnostic, LP_NUM_THREADS=2 | 4 | 26s | 4 | 1208 | 40 | timed exit |
| diagnostic, LP_NUM_THREADS=2 | 32 | 28s | 4 | 1086 | 87 | timed exit |
| diagnostic, LP_NUM_THREADS=2, slicing enabled | 4 | 28s | 4 | 885 | 887 | timed exit, presentation improves but initialization still stalls |

The longer 256-frame scripted-input run reached the title screen, captured its loading and button prompt, read the EA bumper, then stopped at the missing tutorial VP6. Four complete scripted transitions and one final press observed. Last periodic GX report: 806498 commands, 73401 draws, 1957 EFB copies (1873 frame copies), 7 draw-done, 144 texture uploads. Not a completed timed run. Shader cache was warmed between runs; results are not a controlled performance benchmark. The first comparison also changed the software renderer's thread count. The later matched 2-thread diagnostic runs support the queue-pressure hypothesis, but exact causality and hardware-accurate scheduling remain unresolved.

## Diagnostics

tools/queue_diagnostics.py generates a separate video.cpp with opt-in counters. No scheduling behavior changed. Counters collected under qmx.

| Queue limit / variant | Attempts | Deferred | Admitted | Peak queued frames | Peak batch | Remaining queued frames |
|---|---:|---:|---:|---:|---:|---:|
| 4 | 37223 | 37191 | 32 | 421 | 421 | 421 |
| 32 | 52977 | 52896 | 81 | 794 | 794 | 794 |
| 4, sliced | 44582 | 44558 | 24 | 668 | 665 | 532 |

The nominal limit tests current queue occupancy, not incoming record size. Deferred GX records can grow into hundreds of frames and later enter the queue as one batch. This produces large backlog and can prevent the renderer from processing presents/input between frames. The counters do not include the current unsubmitted GX record.

tools/queue_slice.py is a separate optional experiment on the diagnostic renderer. It consumes at most one VC_FRAME marker per slice, preserving record ordering by reinserting the unconsumed chunk at the front; decrements the frame count as markers are consumed. It improves presentation cadence but does not fix initialization with the small queue. Do not promote it to the baseline. Readback paths and gameplay are not verified; disabled-mode equivalence also has not been separately tested. Both manually generated sources compiled and linked. Repository scripts package the tested replacements; full script invocation not yet separately tested.

## Reproduction

Use the existing 31-hook control with the previously documented CP-first, strict disc and KPAD layer. Example:

    SDL_VIDEODRIVER=offscreen EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2 NITRO_CP_FIRST=1 WIIKIT_STRICT_DISC=1 WIIKIT_DISCLOG=1 WIIKIT_PAD='30:A 33:A 36:A 39:A 42:A 45:A 48:A 51:A 54:A' wiiboot /private/disc --symbols /private/generated/symbols.tsv --no-audio --scale 1 --window 320x240 --frames-ahead 256 --watch 5 --dump /private/frames --dump-every 120 --quit-after 56

For the optional diagnostic renderer, generate source using queue_diagnostics.py and link in place of video.cpp. Set NITRO_QUEUE_DIAG=1 for counters. For slicing, apply queue_slice.py to that generated source and set NITRO_QUEUE_SLICE=1. The variables enable by presence, not numeric value. 256 frames is for startup debugging, not a shipping setting; it can introduce latency and unbounded retained record growth. Full disc, Windows, main menu, racing and audible output remain unverified.

Final asset audit: 91/1287 matching paths/sizes, 441035537/1918772458 bytes, zero wrong-size files, 1196 missing. Next: test tutorial transition with real resources, achieve main menu, and design a safe small-queue scheduling fix.
