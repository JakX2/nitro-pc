# PC startup cleanup and HOME disable

The default PC launch now suppresses Wii wrist-strap warnings and the Wii
HOME menu, without skipping original EA movies, save handling or title
screens. This is a startup/input change, not a graphics overhaul.

## HOME

Based on Undercover's post-merge filtering in pc_host.cmake
(blob 30d4078f091509071b761cb4d3091e40e9b55d22).
After keyboard, scripted and SDL gamepad input are merged, clear Remote
0x8000 and Classic 0x0800 on all four channels before publication.
Remove the H binding from newly generated default Classic key files.
Existing owner profiles are not edited; stale HOME assignments and
Guide presses no longer reach the guest. Direct developer launches can
restore the original HOME path with NITRO_WII_HOME_MENU=1; the launcher
explicitly sets 0. Esc host pause, guest Plus and all other buttons remain
unchanged.

## Startup

Based on the Undercover startup investigation, but using Nitro's own
original retail logic. DOL SHA256:
5c5dc9726bf1ed9bf98e97f9aa767d0a7ee29df85afef530c45079250bc3f98f.
WiiKit a60fb598e1e1482be8e674187b088bc5a81cd4f4.

Early callback 8029F150..8029F54C: retain chained callback, abort,
resource readiness and disc-error guards. State 0 registers the
original sampling callback. Redirect only states 1 and 2 (timed
warning holds) to state 3, not state 5. Preserve original internal
fade and black-frame counter, state 4 completion gate and sampling
callback unregister, state 5 and subsequent original cleanup.
The warning draw receives alpha 0 (black), while internal timing is
unchanged. This is not a blanket bypass of boot initialization.

Separate frontend FEWiiStrapScreen callback 801940C0..80194274:
the original 1-second prompt timer is unchanged. Reduce the
15-second auto-dismiss timer to 1 second only when the asynchronous
NFS09_LOGO texture callback 801942D0 has marked its readiness byte
(r13-0x2F97). Retain original script event, dismissal and resource
cleanup path. A brief frontend warning may remain visible, or last
longer if the logo is not ready. Original EA movies remain intact.
No forced completion flags or original game asset changes.

Both callback bodies are fingerprinted before generation of private
build-local replacement sources. Source mismatch fails configuration;
do not bypass the identity check. NITRO_SKIP_WII_STARTUP=0 restores
original timing/appearance for direct developer launches; launcher
sets 1. No proprietary code or assets committed.

## Validation

Privately reconstructed both callbacks from the retail DOL with the
pinned WiiKit emitter; checked the initial and locally refined discovery
boundaries with no inner entries. CMake accepted both fingerprints and
Clang 17 Release compiled both patched callback objects into an isolated
static library using the original WiiKit ppc.h and call declarations.
A deliberately altered callback failed the fingerprint check. A separate
CMake fixture with the actual pinned video.cpp generated the HOME
filter at the expected post-merge anchor and removed the H assignment.
The helper test passed 131604 cases under ASan/UBSan, including all
16-bit button masks, both filter modes, all four Classic channels,
state selection and frontend readiness decisions.

This is source/object-level validation, not a full native executable
link or boot test. The complete generated Windows build and actual
startup, keyboard/pad behavior and frontend appearance need owner
verification. Full video.cpp compilation was not attempted locally
because SDL3 development headers are unavailable. No claim that all
Wii-related frontend screens or graphics have been removed.

## Owner test

Close game and launcher. Run from CLANG64:

    cd ~/nitro-pc
    git pull
    cp -n /c/Nitro/build-release/build/nitro.exe /c/Nitro/build-release/build/nitro-before-startup.exe
    cmake -S /c/Nitro/build-release/generated -B /c/Nitro/build-release/build
    cmake --build /c/Nitro/build-release/build --target wiiboot --parallel 8
    explorer.exe .

Open Nitro Launcher.cmd with the previous working keyboard or PS4
settings. Check cold startup, title/main menu, saved license,
keyboard and mouse navigation, nitro, normal pause, and a race.
Verify H and controller Guide/PS do not open the Wii HOME menu.
The PS button may still be intercepted by Windows/driver software.
If startup fails, use the preserved executable with the previously
working configuration and report the log. Visual changes are deferred;
controller support and accurate input prompts are the next priorities.
