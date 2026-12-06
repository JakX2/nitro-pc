# Executable reconnaissance (2026-12-06)

Inspected both actual owner-provided DOLs. Both pass initialized-section range validation. No native translation or execution attempted.

| Field | Retail | April 2009 prototype |
|---|---:|---:|
| DOL bytes | 6769344 | 6729184 |
| Text bytes | 5462048 | 5567296 |
| Text sections | 2 | 2 |
| Data sections | 8 | 8 |
| Entry | 0x800062f0 | 0x800062f0 |
| BSS base | 0x80670d80 | 0x806665c0 |
| BSS size | 0x107380 | 0xe51f8 |
| Distinct in-text direct linked-branch targets | 20731 | 21064 |
| Distinct out-of-text direct linked-branch targets | 0 | 0 |

SHA-256:
- Retail: 5c5dc9726bf1ed9bf98e97f9aa767d0a7ee29df85afef530c45079250bc3f98f
- Prototype: 8fecae3e9b18aaee5d469f748accf1dfb9cbeb759250615bc6e0e2951e524ca4

Both entrypoints and startup section ranges match, but startup bytes differ. Main text ends at 0x80539900 retail and 0x80553420 prototype. Branch targets are discovery candidates, not a proven function census. Indirect calls, non-linked tail calls, embedded data and conditional branches require separate discovery.

## Debug and engine evidence

Both executables contain CONFIG.TXT, M3GTRCAREERSTART, RwAudioCore and CODEINE strings. The exact strings SkipFERaceID:, SkipFETrackNumber: and SmokeTester.cpp are present in the prototype but absent in the retail raw substring scan. The shared CONFIG.TXT options are not evidence that the corresponding retail handlers remain active. Prototype MemoryProfile.hoo describes allocation categories and debug menus; its existence alone does not establish that debug code is reachable. Both builds use separated CARS, GLOBAL, TRACKS and Sound directories, unlike Undercover's documented ZDIR/ZZDATA layout.

## Reproduction

Run `python tools/inspect_dol.py /path/to/extract/sys/main.dol` for each build. Tested on both DOLs and a truncated input (rejected).

## Toolchain decision

Undercover's WiiKit build wrapper requires a verified symbolized ELF and Undercover-specific disc identity. Do not copy its game-specific addresses, hooks or expected coverage into Nitro. The pinned WiiKit README supports stripped DOL recompilation using signature-derived names and automatic function discovery. Start with that route, obtain names from compatible SDK signatures, and verify hooks individually. Reuse generic host/runtime fixes from Undercover after reviewing their dependencies. Audit FST lookup and audio bank organization independently.

Local build prerequisites: Python, CMake, Ninja, C++20 compiler, SDL3, OpenGL 4.5. Clone WiiKit separately and pin a60fb598e1e1482be8e674187b088bc5a81cd4f4. Run its documented stripped-DOL workflow from the parent directory using an audited symbols.tsv, and retain generated output locally. No symbol map has been produced yet. The analysis environment cannot resolve github.com for git clone; the connector can inspect repository files and commit research but cannot run the compiler on a remote checkout. Next gate: reproducible WiiKit translation report and linkcheck; boot follows only after validation.
