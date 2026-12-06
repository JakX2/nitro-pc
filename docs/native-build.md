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

If the platform lacks GL/glcorearb.h, use actual OpenGL headers or the real SDL3 forwarding declarations as in Undercover's render_build.py. Pass their parent directory as -DNITRO_GL_INCLUDE_DIR=/private/gl-headers. Do not stub the GL calls. The Linux test configured with the supplied SDL3 source build's SDL3Config.cmake and compiled all 13 wiikit_hw objects. Full CMake wiiboot link and Windows steps are not yet tested. The earlier manually linked Linux runtime is the reference.

In the same shell, for startup diagnosis only:
    
    export NITRO_CP_FIRST=1
    export WIIKIT_STRICT_DISC=1
    export WIIKIT_DISCLOG=1
    export NITRO_QUEUE_DIAG=1
    /private/build/wiiboot /private/disc --symbols /private/generated/symbols.tsv --no-audio --scale 1 --window 640x480 --frames-ahead 256 --watch 5

On Windows use wiiboot.exe, keep SDL3.dll on PATH. The large queue is NOT a normal gameplay setting. CP-first is experimental and enabled by presence of its variable. Unset the variable to disable. The strict disc option stops on absent/unreadable file regions and does not fabricate data. Audio and input beyond scripted A, full menu and Windows remain unverified. Compare with the Linux baseline before adding new fixes.
