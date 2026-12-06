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
