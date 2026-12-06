# Day 1: CP/VI ordering experiment and KPAD sample layout

Retail 31-hook translation, Linux clang++ 17, real SDL3, offscreen OpenGL 4.5 llvmpipe, strict disc reads. Partial extract unchanged (60/1287 size-matched files). All probes are bounded startup tests, not FPS benchmarks or verified gameplay.

## Reproduced wait

Audio disabled, frames-ahead 4: unmodified runtime stalled at 55 frame copies in 12 s. Instrumented generated fn_802B28F0 loop reproduced at 44 frame copies in 10 s. The counter at object+0x30 is the graphics queue list length (increment in fn_802B2960 and decrement via fn_802B2BA0 -> fn_802B2C20); object+0xA4 is its limit. Sample from the stalled loop: count=1, limit=1, MSR=0x1032 (EE clear), CP status=0x001e, CP control=0x0037, PI cause=0x00010940, PI mask=0x00004ff8. FIFO read pointer and breakpoint both 0x01336520. The asserted CP breakpoint interrupt (PI bit 0x800) is unable to run inside the waiting VI interrupt. The matching SDK functions OSYieldThread, GXCopyDisp, GXFlush, OSDisableInterrupts and OSRestoreInterrupts were corroborated via Undercover's symbolized ELF.

## Experiment

When NITRO_CP_FIRST is present in the environment, withhold VI from the PI cause read while an unmasked CP breakpoint is asserted and the SDK CP interrupt mask bit is clear. Leave the actual VI latch intact, so the original SDK can process it after CP clears. No guest code or queue counters are changed. This is a hardware-timing workaround, not a proven model of real Wii interrupt priority; it may starve VI if CP never clears. Default behavior unchanged when the variable is absent (setting it to 0 still enables the experiment).

Generate a separate source with tools/cp_first.py and compile it in place of the pinned hw.cpp. Manually applied exact replacement compiled and linked. Diagnostic generated-source instrumentation was private and is not required for the runtime change.

| Probe | Duration | EFB copies | Result |
|---|---:|---:|---|
| unmodified CP ordering, no audio | 12s | 55 | stall |
| diagnostic counter trace, no audio | 10s | 44 | stall |
| CP first | 12s | 702 | timed exit, no repeat of prior stall |
| CP first | 20s | 1203 | timed exit, no repeat of prior stall |
| CP first + KPAD sample correction | 16s | 954 | timed exit |
| CP first + KPAD sample correction | 29s | 1715 | timed exit |

## KPAD ABI

Retail KPADRead body at 0x80503324 multiplies sample index by 0xB0. The game loop at 0x80220E38 and channel stride at 0x80220E84 corroborate the same size. WiiKit defaults to 0xF0. Set 0xB0 in a game layer (runtime/nitro_layer.cpp); this does not prove all member semantics. Layer compiled and linked; install confirmed in logs. No scripted button transition appeared in the diagnostic KPADRead hook during these rendered probes.

## Remaining startup state

Private stage trace at 0x8029F4B0: stage 0 at 0 ms, stage 1 at 522 ms, stage 2 at 1535 ms, stage 3 at 20523 ms, stage 4 at 21127 ms. Stage 4 waits for byte r13-0x2DB0, set by fn_8022A200 after game startup work. The 29s probe reached stage 4, not stage 5; no verified visible menu. Main-thread samples include initialization routine fn_80333C40. Undercover comparison identified __AIDHandler at 0x80496270 (normalized exact, 168 bytes), __AXOutNewFrame at 0x8049866C (99.34%, 608 bytes), and OSReceiveMessage at 0x805133D0 (normalized exact, 220 bytes). These names are research evidence, not newly installed hooks. Investigate initialization work and audio callback behavior next. The existing diagnostic probes have not validated Windows, gameplay, input or audible sound.

No proprietary assets or generated game code committed.
