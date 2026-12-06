# Day 1 continuation: asset progression and strict disc reads

2026-12-06. Retail 31-hook executable retained unchanged except for an optional disc diagnostic. Initial extract: 22/1287 matching files, 2,993,734 bytes. Final staged extract: 60/1287 matching files, 346,474,737 of 1,918,772,458 bytes; zero wrong-size files. This is a partial extract, not proof of a complete filesystem.

## Staged and tested progression

| Headless probe | Newly supplied resources | Result |
|---|---|---|
| global3 | GLOBALB and other global metadata | passed prior fault, reached DYNTEX.BIN, SIGSEGV |
| global4 | DYNTEX.BIN | reached shared CARS textures, SIGSEGV |
| global5 | shared CARS textures, French strings, save artwork and main frontend bundles | reached WHEELS/TEXTURES.BIN, SIGSEGV |
| global6 | wheel textures | reached PRECOMPVINYLS.BIN, SIGSEGV |
| global7 | precomputed vinyls | reached PRECOMPAMASK.BIN, SIGSEGV |
| global8 | masks and logos | timed exit 0 after 9 s, six guest threads, 512 EFB copies; frontend audio reads |
| global9 | ten CSI files and two FE_COMMON ABK banks | timed exit 0 after 9 s, 517 EFB copies |

Missing regions previously returned zero bytes indistinguishable from normal padding. The observed progression supports a missing-resource confounder; it does not prove that every previously faulting instruction or loaded resource is correct.

## Strict diagnostic

tools/strict_disc.py checks the pinned upstream disc.cpp digest, generates a separate modified source, and preserves the original when WIIKIT_STRICT_DISC is not set to 1. In strict mode only, missing FST files, failed seeks, and short reads terminate with rt_die and a guest backtrace; intentional gaps remain zero-filled. No game code or assets are patched. Compiled with clang++ 17, linked in place of disc.o with the actual SDL3 runtime and 31-hook translation.

Strict probe 1: exit 1, first missing CARS/PLATES/GEOMETRY.BIN. Strict probe 2 after staging plate geometry: exit 1, missing Sound/Global/FE_COMMON_STR.ast. Strict probe 3 after staging the authentic 259,117,888-byte AST: timed exit 0, 12 seconds, 6 guest threads, 155263 GX commands, 4921 draws, 708 EFB copies, 2 draw-done, no texture uploads (headless). No strict missing/short-read failure in that run. A repeated main-thread stack includes 0x800BA920, 0x80220C00 and 0x8011C8C0; disassembly shows WPADProbe and KPADRead calls in 0x80220C00. No confirmed menu state.

## Rendering discrepancy

Default offscreen run with the partial extract stopped advancing at 39 EFB copies and a repeated stack in 0x802B28F0 via 0x8029F150 and __VIRetraceHandler. In 0x802B28F0 the guest loops while a predicate returns zero and calls 0x80515FAC, which matches Undercover OSYieldThread (60 bytes, normalized instruction sequence). This is a timing-sensitive wait observed in a retrace callback, not proof of the underlying scheduler cause.

After staging the AST, a strict offscreen probe with --frames-ahead 4 --input keyboard and scripted A presses at 5,7,9 seconds ran 10 seconds, reached six threads, 186 EFB copies, 476 host presents and 182 rendered draws, then stopped making guest frame progress while inside a retrace callback. Strict mode did not detect a missing read. The visible frontend remains unverified. No FPS performance claim.

## Reproduction

The previously committed expanded hook generator requires the exact private discovery JSON. tools/make_discovery_cache.py now deterministically regenerates it from the retail DOL and pinned WiiKit. Verified byte-for-byte identical to the existing cache (35086 units, 43 inner entries). Example:

    export PYTHONPATH=/private/toolchain
    python tools/make_discovery_cache.py /private/retail.dol /private/cache.json
    python tools/translate_input_expanded.py /private/retail.dol /private/cache.json /private/generated
    python tools/strict_disc.py /private/toolchain/wiikit/runtime/disc.cpp /private/disc-strict.cpp

Compile the generated disc-strict.cpp in place of the upstream runtime disc.cpp. Set WIIKIT_STRICT_DISC=1 for diagnostics; WIIKIT_DISCLOG=1 records file reads. Runtime link and strict behavior verified on Linux; Windows and the committed expanded wrapper's complete end-to-end invocation remain untested. Next: isolate the retrace/yield wait, audit input sampling ABI, compare timing with Undercover, then test with a full owner-local extract.
