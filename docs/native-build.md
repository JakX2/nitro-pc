# Owner-local native build (experimental)

Requires Python, pinned WiiKit at a60fb598e1e1482be8e674187b088bc5a81cd4f4, CMake/Ninja, Clang C++20, SDL3 development libraries and OpenGL 4.5. Windows: use an MSYS2 CLANG64 shell with matching toolchain and SDL3 packages. No game files or generated code should enter Git.

Keep a private sibling directory containing the extracted retail Wii disc (sys/main.dol, sys/fst.bin and other system files; files/ contains the original data). First check:
    
    python tools/audit_disc.py /private/disc

The audit must be complete before interpreting asset-dependent faults. The current research used a partial extract. Set PYTHONPATH to the parent of the extracted wiikit package. Use new private output directories:

    python tools/make_discovery_cache.py /private/disc/sys/main.dol /private/cache.json
    python tools/translate_input_expanded.py /private/disc/sys/main.dol /private/cache.json /private/generated

Create /private/patches and use the exact pinned runtime sources:

    python tools/cp_first.py /private/wiikit/runtime/hw.cpp /private/patches/hw.cpp
    python tools/strict_disc.py /private/wiikit/runtime/disc.cpp /private/patches/disc.cpp
    python tools/queue_diagnostics.py /private/wiikit/runtime/video.cpp /private/patches/video.cpp

The video replacement is optional; the first two are required by the extra CMake file. Use the actual path to the repo and SDL3 package configuration (adjust drive letters on Windows):

    cmake -S /private/generated -B /private/build -G Ninja -DCMAKE_CXX_COMPILER=clang++ -DCMAKE_BUILD_TYPE=Debug -DWIIKIT_EXTRA=/path/to/nitro-pc/runtime/nitro_extra.cmake -DNITRO_RUNTIME_PATCH_DIR=/private/patches -DSDL3_DIR=/path/to/SDL3/cmake
    cmake --build /private/build --target wiiboot --parallel 4

If the platform lacks GL/glcorearb.h, use actual OpenGL headers or the real SDL3 forwarding declarations as in Undercover's render_build.py. Pass their parent directory as -DNITRO_GL_INCLUDE_DIR=/private/gl-headers. Do not stub the GL calls. The Linux test configured with the supplied SDL3 source build's SDL3Config.cmake and compiled all 13 wiikit_hw objects. Full Linux CMake wiiboot link has since passed, and the resulting executable reached the original main menu and Arcade car selection (see day1-main-menu.md). Windows steps remain untested.

In the same shell, for startup diagnosis only:
    
    export NITRO_CP_FIRST=1
    export WIIKIT_STRICT_DISC=1
    export WIIKIT_DISCLOG=1
    export NITRO_QUEUE_DIAG=1
    /private/build/wiiboot /private/disc --symbols /private/generated/symbols.tsv --no-audio --scale 1 --window 640x480 --frames-ahead 256 --watch 5

On Windows use nitro.exe (the CMake target remains wiiboot), keep SDL3.dll on PATH. The large queue is NOT a normal gameplay setting. CP-first is experimental and enabled by presence of its variable. Unset the variable to disable. The strict disc option stops on absent/unreadable file regions and does not fabricate data. Audio, controls beyond scripted A, other menu paths, practical frame pacing and Windows remain unverified; Arcade menu selection has passed on Linux. Compare with the Linux baseline before adding new fixes.

## One-command alternative (new)

From the repository in a Windows MSYS2 CLANG64 shell, with Python 3.9+ and the pinned WiiKit directory, use:

    python tools/build_native.py --disc C:/Nitro-private/disc --wiikit C:/Nitro-private/wiikit --work C:/Nitro-private/build-work --jobs 4

Pass --sdl3-dir or --gl-include only if CMake cannot locate the real installed dependencies. The wrapper defaults to a Debug build and requires a complete disc extract; --allow-partial-disc is research-only. --configure-only prepares the project without compiling. The individual manual build steps are verified on Linux; the new wrapper's help and incomplete-disc rejection were tested, but its full standalone generation/build invocation and Windows execution are not yet verified. Do not treat successful compilation as successful guest boot.

## Launcher-compatible Windows release layout

For a new installation using the launcher defaults, place the private
extracted disc at `C:/Nitro/nitro unpacked` and pinned WiiKit at
`C:/Nitro/wiikit`. In CLANG64, from the repository root:

    python tools/build_native.py --disc "C:/Nitro/nitro unpacked" --wiikit C:/Nitro/wiikit --work C:/Nitro/build-release --config Release --audio-experiment --jobs 8

The work directory must not already exist. For existing owner builds,
use the incremental CMake commands instead; do not delete the working
build to satisfy the wrapper. Add `--windows-icon C:/Nitro/nfsnitro.ico`
if the local icon exists. It is not downloaded or distributed. Omit
`--audio-experiment` for unchanged audio behavior. When selected, the
wrapper runs the existing fingerprint-checked preparation after the
translation report is validated and before CMake configuration. Any
failure stops the build; the private original generated sources are
backed up by that script. Audio controls in the launcher require the
experimental patch, and neither its guard nor buffer is active in an
unpatched binary. Runtime defaults remain guard off and 20 ms when
launched directly without overrides.

The seven asset-free tests in tools/test_build_native.py passed locally
with mocked audit, generation and CMake stages. The fresh wrapper path,
actual audio fingerprints and Windows icon resource build were not
executed end-to-end in this round.

## Source preparation compatibility

The CP-order, strict disc, queue diagnostics and optional research-only
wait-disc generators accept the exact pinned source with LF or CRLF line
endings. Hashes are checked after normalizing CRLF to LF; all other source
changes still fail closed. Generated output uses LF bytes on every host,
including Python 3.9 on Windows. The asset-free CI suite executes these
scripts against the actual public pinned WiiKit checkout in addition to
the mocked build orchestration tests. This is not a full retail translation
or Windows game build.

## Updating the existing Windows build

In the existing CLANG64 shell, preserve the current executable and
controller helper before rebuilding. See the [release checklist](release-validation.md)
for exact commands and rollback boundaries. The target wiiboot now also
builds the separate nitro-pad-capture.exe beside nitro.exe, using the
same SDL3 package. It is required for physical controller capture and
automatic startup detection; fixed profiles and manual binding edits
do not require it. A new complete retail translation is not normally
needed for these runtime/launcher updates. CMake configuration must
succeed against the original pinned runtime and existing private sources.
