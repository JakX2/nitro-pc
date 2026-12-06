# First hardware runtime execution (Linux x86-64)

2026-12-06. Retail Wii DOL and pinned WiiKit as before. Undercover's symbolized ELF SHA-256 fd9681f2b06e961667bcad2eea6aaf6c762e0f30d666376d1ebb5f2946455ab0 supplied as a private comparison reference. SDL archive SHA-256 255f4494e62f593273a2dc7fda8b279df49f6e762021394b5db48ab618506abe.

## SDK hook evidence
Eight preliminary exact or normalized matches were found; only the four startup-critical hooks below were enabled. No Undercover address was copied directly.

| Name | Nitro address | Bytes | Evidence |
|---|---|---:|---|
| OSSaveContext | 0x8050e86c | 128 | exact function bytes |
| OSLoadContext | 0x8050e8ec | 216 | 4 relocated address words, otherwise identical |
| OSCreateThread | 0x80515fe8 | 620 | 10 branch/address relocation words, otherwise identical |
| RealMode | 0x80513a70 | 24 | exact function bytes; observed rfi failure before hook |

The first three hooks passed the runtime's OS hook gate. Guest startup then stopped at rfi 0x80513a84. Enabling RealMode, which is an existing WiiKit flat-address-space hook, resolved this observed failure. Four hooks generated, 35,135 entries retained.

## Actual runtime build and execution
Compiled SDL3 from the supplied source archive; linked the actual runtime (os, hw, gx, ios, sysconf, disc, boot, wpad, ax, audio, video, gxshader, gxtex, wiiboot) with all recompiled objects and SDL3, using clang++ 17, -std=c++20 -O0. Reused the Undercover forwarding-header approach to obtain real OpenGL declarations from SDL3, not a graphics stub. Linux wiiboot about 41.6 MB.

Private disc staging: retail sys/{main.dol,boot.bin,bi2.bin,fst.bin,apploader.img}, ticket.bin, tmd.bin and an empty files directory. No full assets, ROM fonts, or DSP coefficient table staged.

```sh
wiiboot /private/disc --symbols /private/generated/symbols.tsv --no-video --no-audio --watch 1 --quit-after 7
```

Actual result: exit 0 via timed shutdown, original entry 0x800062F0, three guest threads reported; final GX counters 89,118 commands, 2,828 draws, 11,312 vertices, 409 EFB copies, 0 texture uploads. IOS missing-device warnings for /dev/net/kd/request, /dev/net/kd/time and /dev/usb/oh1/57e/305. The watch repeatedly shows the same main thread stack; startup may be waiting for controller/device input. No frame pixels, sound, frontend or gameplay verified. Frame-copy count is not a displayed FPS benchmark. No Windows run.

## Reproduction
`PYTHONPATH=/private/toolchain python tools/translate_boot_hooks.py /private/retail.dol /private/undercover.elf /private/generated`

New wrapper adds digest and extent checks to the manually tested generation path; full standalone wrapper has not been rerun. Use the existing WiiKit runtime CMake target wiiboot with real SDL3, or compile the above runtime units and link existing translation objects. Undercover's render_build.py documents the SDL forwarding header method. Next: validate additional WPAD/KPAD and console hooks, stage original assets, run controlled renderer/input startup, investigate repeated stack and translation gaps.
