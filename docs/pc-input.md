# PC keyboard controls and Nitro original-data audit

## Original game evidence

Retail R7XE69 DOL SHA256 5c5dc9726bf1ed9bf98e97f9aa767d0a7ee29df85afef530c45079250bc3f98f.
Owner-local extracted CONFIG.TXT (1667 bytes) begins UseThisConfigFile: 0.
It contains developer race/AI/track/vehicle/debug/audio flags, not a PC
keyboard binding table. Do not enable it or edit it as a control file.
The FST also contains HOMEMENU/config.txt (35 bytes, not inspected here)
and FRONTEND/AptScreens/screens/MainMenu/M03b_Controls.{apt,bin,const,geo}.
The actual M03b_Controls.const contains five schemes (Remote, Nunchuk,
Wheel, Classic, GameCube), controller diagram identifiers and
CTRL_GAMEACTION_* localization keys. Classic B = nitro, A = pickup,
Y = look back, L/R = brake/gas. Do not transplant Undercover's X/Y/ZR
game action mapping. English_Global.bin and Labels_Global.bin have
matching 1402-entry little-endian hash/offset tables, text base 0x2bf4.
English file SHA256 a82e594dfda8170ea0371100830828837ecb5f52fe1306e12657e44dded2f8ec.
The DOL contains InputMapping, KeyboardDevice and KeyboardManager.cpp
strings, but a usable original USB keyboard gameplay implementation
has not been established. No original data is modified or published.

Nunchuk actions were corroborated with the original frontend strings
and https://strategywiki.org/wiki/Need_for_Speed:_Nitro/Controls
(revision 906511). The PC layout is inspired by the Undercover project
and Most Wanted-style arrows/WASD bindings. Nitro combines braking and
drift initiation; separate Undercover handbrake/Speedbreaker controls
are not asserted.

## Launcher and runtime

Original remains the default. Existing keys.txt, save files, mouse
pointer and normal launcher settings are preserved. Select Arrows or
WASD with input=keyboard after rebuilding. They set NITRO_PC_NUNCHUK=1
and pass a separate profile via --keys. WiiKit's existing Nunchuk
bridge publishes stick position, Remote buttons and pointer on channel
1; this is an opt-in change to the original console device identity.
NITRO_PC_PROMPTS=arrows|wasd enables only the matching fixed-profile
English overlay. The launcher checks normalized SHA256 of shipped
presets. The overlay matches the retail English file using its size,
full 64-bit FNV-1a fingerprint and table structure, then modifies 12
identified strings in memory with fixed-length slots. All offsets,
total file size and other disc reads remain unchanged. Other languages
and revisions retain original text. Original diagrams and glyphs
remain; shared action text may also be visible while browsing another
controller's diagram. Custom retains original in-game text rather
than showing stale fixed keys. Never manually set NITRO_PC_PROMPTS
with a mismatching keys file.

| Action | Arrows | WASD |
| --- | --- | --- |
| Accelerate | Up | W |
| Brake/reverse/drift | Down or Space | S or Space |
| Steer | Left/Right | A/D |
| Nitro | Left Alt, Right Alt, X | same |
| Pickup / drag shift up | E | same |
| Look back / drag shift down | Q | same |
| Reset car | R | same |
| Game pause | Tab | same |
| Menu accept/back | Enter/Backspace or left/right mouse | same |
| D-pad navigation | W/A/S/D | Arrow keys |

Escape remains WiiKit's host pause dialog, F11 / Alt+Enter fullscreen.
The original Remote 1/2 are also retained. Mouse click may have racing
actions because original A/B are shared between menu and driving.
No context-dependent remap or real motion steering claim.

Edit key bindings on a PC preset opens the adapted graphical editor
with 17 virtual controls, comma-separated SDL names, duplicate and
required-key validation, fixed mouse/menu aliases, reset arrows/WASD,
atomic save and backup to C:\Nitro\nitro_keys_custom.txt. A saved
custom profile is selected automatically. Original opens the old
keys.txt editor instead. Pad/auto use the original path and do not
enable the keyboard Nunchuk bridge. Full arbitrary press-to-bind
capture, dynamic custom in-game text/glyphs, gamepad and split-screen
validation remain future work.

Source provenance: Undercover's pc_custom_bindings.ps1 blob
473169778ac5c3f64ae9e02c0a66ffc9841db974. WiiKit source is pinned
a60fb598e1e1482be8e674187b088bc5a81cd4f4.

## Validation

Local Linux CMake/Ninja incremental link succeeded with the new game
layer and generated disc.cpp overlay; no original translation units
regenerated. The exact repo header blob afbd5043aa82f89afcb6548dcc3f4a6e9a783d2f
passed Clang C++17 -Wall -Wextra -Werror ASan/UBSan tests against the
actual owner-private English file: both profiles, unchanged size and
table, title replacement, repeated partial reads, unrelated paths,
changed source rejection and custom disabled. All 67 non-mouse SDL
key names in the editor's whitelist resolved in the pinned local SDL3.
12-second Nunchuk-only smoke test exited 0; two short 8-second
headless smoke tests (original and WASD with overlay) exited 0 and
the WASD startup markers confirmed both features. These are boot
tests on partial disc, Linux software OpenGL, not keyboard driving
validation. Actual in-game text visibility, mouse interactions with
Nunchuk, driving, custom editor/INI behavior and Windows compilation
remain owner test items. PowerShell/WinForms unavailable locally.
No audio timing or queue fix is introduced by this change.

## Owner Windows test

Close Nitro and its launcher. In CLANG64:

    cd ~/nitro-pc
    git pull
    cp -n /c/Nitro/build-release/build/nitro.exe /c/Nitro/build-release/build/nitro-before-pc-input.exe
    cmake -S /c/Nitro/build-release/generated -B /c/Nitro/build-release/build
    cmake --build /c/Nitro/build-release/build --target wiiboot --parallel 8
    explorer.exe .

Open Nitro Launcher.cmd; select keyboard + wasd (or arrows). Start
with 1x and the original 256-frame queue to isolate input changes.
Enable detailed diagnostics if needed. Verify frontend clicks, car
selection, gas/brake/steer, nitro, pickups, look-back, reset, pause,
tutorial/control-screen text, then complete a race. Check stderr log
for 'nitro input: keyboard Nunchuk bridge enabled' and
'nitro input: English keyboard prompts (wasd)'.
If necessary select original and restart. Original settings and
original game assets are retained. The older executable backup is
also available. Don't ship the generated English asset or original
game binaries.

## Physical keyboard capture

Each custom keyboard row has a Set key button. The modal WinForms
capture reads Windows physical scan codes and converts them to the
SDL scancode names used by the pinned runtime. It distinguishes arrows
from numpad keys, left/right modifiers and main/numpad Enter. Escape
cancels; unsupported keys do not alter the field. Set key replaces the
row's bindings except for mandatory menu aliases on A/B; manually type
comma-separated alternate keys and mouse buttons when needed. Duplicate
and required-key validation still runs before saving. The capture is
active only while the modal dialog has focus, and its message filter
is removed on exit. Keyboard layouts that generate synthetic modifier
events (e.g. AltGr) can require manual entry. Automated tests compile
the helper and check every supported non-mouse SDL name plus alias
preservation. Interactive Windows capture has not been tested here.

## Fixed keyboard menu selection update

Arrows now uses W/A/S/D for the virtual D-pad; WASD uses arrow keys
for the virtual D-pad. In the WASD preset the previous arrow aliases
for steering and unused vertical analog stick have been removed to
avoid duplicate bindings and accidental concurrent virtual inputs.
Primary driving controls, Space brake/drift, Enter/Backspace and
mouse menu aliases, reset, pause and nitro are unchanged. Existing
custom files are not migrated or rewritten. A newly saved custom
profile starts with the selected preset's navigation keys; users can
edit those independently. The known shared DPAD glyph recognizes
WASD, arrows and legacy IJKL custom navigation; any other layout
keeps the original directional glyph. No context-sensitive switching
is attempted. In-game selection and racing still require owner testing.
