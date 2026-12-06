# Day 1: tutorial, first-run save and frontend APT loading

2026-12-06. Retail 31-hook control, Nitro KPAD 0xB0, CP-first workaround, strict disc reads, SDL offscreen, llvmpipe OpenGL 4.5, 320x240 window, native EFB scale, no host audio. The private frame captures were inspected; not committed. All tests are startup diagnostics, not performance or gameplay validation.

## Observed milestones

1. With the tutorial VP6 and English SPS present, the 256-frame queue control naturally advanced beyond the title screen and rendered a frame from the tutorial movie. The scripted A presses reached KPAD. Captures then show the original save creation confirmation and "Saving in progress".
2. The original game wrote 16 files under the private NAND title data path (R7XE): six UPA files, six UPR files, GPA, GPR, GBP and banner.bin. Total sizes and presence observed; save integrity and complete profile reload not verified. The strict disc read stopped at the missing FRONTEND/AptScreens/main.apt. No synthetic save or forced guest state.
3. After staging main.apt/main.const, shared library, popup and main-menu dependencies, a new control reached C01_PlayerSetup.apt. That file was absent.
4. After staging the career player setup and license bundles, a subsequent control read C01_PlayerSetup.apt, StateManagerComponent, FooterAnimation, WiiText, stdVirKB, artLibrary, stdPopupNFS and autosaveicon. Strict mode then stopped at controls/debugger.apt. All three debugger resources are now staged, but not yet tested on the 256-frame control. No confirmed visible player setup or main menu.
5. The final disc audit was 154/1287 matching paths/sizes, 453697268/1918772458 bytes, zero wrong-size files, 1133 absent. Staging is partial and the audit is not a content hash check.

## Smaller-queue negative experiments

- Recompiled only the diagnostic video.cpp at -O2 (all other objects unchanged). Four-frame queue, copied NAND/shader cache, LP_NUM_THREADS=2. Warning stage 4, no init completion. 142727 submit attempts, 142694 deferrals, 33 admissions, peak batch 1247 frames; 3277 renderer frames and 36 presents. The host quit summary appeared but external timeout returned 124. Not a clean completion or FPS benchmark.
- Independently tested early PE draw-done notification at GP stream decode instead of the renderer's VC_DRAWDONE marker (optional local-only diagnostic, original upstream gx.cpp SHA-256 41ab3aaa4414cb10b79f7cc9e5c9e12f3ed61d16ce3e095269e3d7216eac588a). Four-frame queue, separate NAND copy, otherwise baseline diagnostic objects. Warning stage 4, only one draw-done, 124607 submit attempts, 124582 deferrals, 25 admissions, peak batch 1550; 1915 renderer frames and 26 presents; exit 0. No improvement, not promoted or committed as a runtime change. Early completion could violate GP semantics.
- Tests do not isolate every scheduling variable (saved state/cache differences, software rendering and trace overhead). They rule out neither actual GPU completion issues nor other hardware timing bugs. The 256-frame route remains a debugging workaround, not a practical gameplay setting.

## CMake build integration

runtime/nitro_extra.cmake replaces only the selected runtime sources in WiiKit's existing wiikit_hw object target and adds the Nitro-specific KPAD layer to wiiboot. Original generated translation sources are not changed. The Linux configuration using real SDL3, Clang 17, Ninja and the real SDL OpenGL forwarding headers passed; all 13 wiikit_hw source objects compiled via CMake. Full wiiboot CMake link, generated source build and Windows execution through this route remain unverified. Unlike diagnostic manually linked builds, this CMake route uses stock wpad.cpp (no extra input trace) and uninstrumented guest translation unless explicitly configured otherwise.

See docs/native-build.md for local preparation. No original game binaries, generated code, screenshots, save data or raw logs committed.

Next: retest after debugger staging with the successful large-queue control, complete first player setup and capture the menu, then test native Windows. Resolve bounded backpressure without weakening GP completion semantics.
