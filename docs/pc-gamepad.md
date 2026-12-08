# PC gamepad mode (development preview)

The launcher Input device = pad now opts in to NITRO_PC_GAMEPAD=1 and
--input pad. Connect an SDL-compatible controller before launching.
Keyboard and auto retain their previous behavior; keyboard Nunchuk
and direct gesture boost are not enabled in the pad mode. This is a
startup selection, not hot switching between keyboard/mouse and pads.

The existing WiiKit SDL3 gamepad enumeration, radial stick dead zone,
channel allocation, connection reporting and rumble path are reused.
PC gamepad input uses the original Classic Controller service with
the retail 0xB0 KPAD stride. Original M03b_Controls.const lists
Classic A pickup, B nitro, Y look back, L/R brake/gas, left analog
steering. The PC mapping uses physical positions, independent of
SDL's controller labels.

| PC input (Xbox / PlayStation) | Guest Classic input |
|---|---|
| A / Cross | A (accept / pickup) |
| B / Circle or X / Square | B (back / nitro) |
| Y / Triangle | Y (look back) |
| LT / L2 or LB / L1 | L (brake) |
| RT / R2 or RB / R1 | R (accelerate) |
| Left and right sticks | Left and right Classic sticks |
| D-pad | D-pad |
| Menu / Options | Plus |
| View / Share | Minus (original guest behavior) |

Analog triggers retain their normalized 0..1 values, with the
corresponding digital L/R bit asserted above 0.15; the shoulder
buttons are full-travel aliases. Whether the original game's Classic
path consumes proportional trigger values remains unverified. No
separate handbrake, reset-car action on Minus, or PC-specific drag
mapping is claimed. Guide/Home is not forwarded by the new profile.

No original art is replaced in this patch. Classic Controller art is
the accurate description of the virtual guest device, though the
physical controller differs. The next UI milestone is a keyboard
diagram on player sign-in and device-specific PC controller diagrams
and glyphs. Do not globally swap shared controller textures: other
schemes, sign-in slots and multiplayer could be affected.

## Validation

The local Linux incremental build compiled the new game-layer and
video object and linked successfully against the pinned WiiKit and
real SDL3. The exact mapping helper was tested with an SDL virtual
gamepad under ASan/UBSan, -Wall -Wextra -Werror: twelve digital
mappings with release, neutral state, half/full trigger travel,
stick dead zone, diagonal normalization, and detach all passed.
See tests/test_pc_gamepad.cpp. Compile without NDEBUG and link SDL3
with include paths for runtime/, pinned WiiKit runtime/ and SDL3.

A 12-second offscreen native boot with a virtual SDL pad on channel
one exited 0; the original warning screens and EA intro rendered.
The log reported "nitro input: PC gamepad Classic bridge enabled"
and 'video: pad "Nitro test pad" (standard) on channel 1'.
This is not evidence of physical pad compatibility, successful
race driving, UI sign-in, hotplug in-game, analog pedal response,
rumble, or multiplayer. Windows compilation and the launcher UI
remain owner test items.

## Windows test

Close game and launcher. In CLANG64:

    cd ~/nitro-pc
    git pull
    cp -n /c/Nitro/build-release/build/nitro.exe /c/Nitro/build-release/build/nitro-before-gamepad.exe
    cmake -S /c/Nitro/build-release/generated -B /c/Nitro/build-release/build
    cmake --build /c/Nitro/build-release/build --target wiiboot --parallel 8
    explorer.exe .

Open Nitro Launcher.cmd, choose input = pad, connect a controller
before Play, and use the known baseline graphics/audio settings.
Test title and player sign-in, A/Cross, B/Circle, D-pad navigation,
steering, gas/brake, nitrous, pause, and pickup. The keyboard and
mouse are not intended to drive guest menus in this mode. If needed
return to the launcher, select input = keyboard and the previous
keyboard profile. Exit normally and inspect the startup markers
and any controller messages in the stderr log.


## Explicit launcher device selector (2026-12-07)

The owner confirmed DualShock 4 detection on Windows and supplied the
player sign-in screen displaying the original Classic Controller.
Actual race driving, rumble and multiplayer are not yet qualified.

The new Control scheme dropdown separates Keyboard + mouse, Xbox,
PS4 / DualShock 4, Generic PC gamepad, Wii Classic Controller (SDL
adapter), Wii Remote (keyboard/mouse emulation), Wii Remote + Nunchuk
(emulation) and the original legacy automatic input path.

Xbox, PS4 and Generic use the previously implemented positional PC
mapping. They do not filter SDL devices by brand or enable new
in-game artwork. The launcher shows the selected device's controls.
Keyboard keeps existing Original/Arrows/WASD/Custom selection; the
editor is disabled for non-keyboard modes. Original Classic uses the
upstream positional mapping and a separate fixed keys file with
Face Buttons = Position; NITRO_WII_CLASSIC=1 selects the original
Classic guest service without the PC remapping. A compatible SDL
adapter/driver is required, and physical Classic hardware is not
verified. Wii Remote and Nunchuk emulation reuse keyboard/mouse;
Nunchuk uses fixed arrows and the validated direct nitro hook with
original text and artwork. Physical Wiimote motion/IR, Wii Wheel
motion steering, GameCube PAD service and mixed-device split-screen
are not implemented by this update.

Saved legacy input=keyboard/pad/auto maps to keyboard/pc_auto/
legacy_auto respectively. Explicit control_scheme wins regardless of
INI order. Save or Play rewrites the settings using control_scheme;
DryRun leaves the file untouched. Every launch resets all scheme
environment switches, avoiding stale settings from another scheme.
No save or existing key profile is modified.

Validation: exact nitro_layer.cpp Git blob
757d133623100c757a017c869b9b93809d40dd44 compiled locally with
Clang C++17 -O2 -Wall -Wextra -Werror against the owner-supplied
pinned WiiKit headers. Source inspection verified the upstream
Classic positional mapper and --input/--keys parser. No full link,
Windows execution or physical Classic test was performed this round.
PowerShell/WinForms is unavailable locally. Run
launcher/test_nitro_control_schemes.ps1 with Windows PowerShell to
check all 32 scheme/profile combinations and seven dry runs. These
tests have been written but not run here. Rebuild the existing
CMake target wiiboot before testing the new Classic mode.

## Asset-free controller regression follow-up

The PC mapper now rejects non-finite dead-zone settings by falling back to
0.15; finite values retain their prior clamp. This protects both guest
stick coordinates from NaN without changing normal control mappings.
The virtual-pad test now includes malformed configuration, simultaneous
pedals/steering/nitro and release of overlapping nitro aliases. A CMake
harness uses actual pinned WiiKit headers and SDL3 (no fabricated guest
structs). CI builds SDL 3.2.30 from commit
f5e5f6588921eed3d7d048ce43d9eb1ff0da0ffc and runs the input and startup
helper tests. This is not a physical controller or Windows race test.

## Custom PC gamepad

Choose Custom PC gamepad in the launcher (or Edit pad bindings from
Xbox, PS4 or Generic PC gamepad). Assign actions to ten physical
positions: A/Cross, B/Circle, X/Square, Y/Triangle, Menu/Options,
View/Share, LT/L2, RT/R2, LB/L1 and RB/R1. Choose left or right stick
steering and Xbox or PS4 artwork. Accept/pickup and Back/nitro are
shared original guest actions; this is not separate race/menu remapping.
D-pad remains fixed. Multiple inputs can share an action; the maximum
travel is used. Triggers preserve analog travel when mapped to pedals;
other trigger actions use the existing 0.15 digital threshold. Required
actions cannot be left without a binding.

Saved profile: C:\Nitro\nitro_pad_custom.txt, separate from existing
keyboard and launcher configuration. Missing profile uses the default
mapping; editing saves atomically and preserves a backup. Fixed Xbox,
PS4 and Generic schemes clear custom configuration on launch.
All SDL controllers in the session use the same mapping. No per-player
or live switching, axis inversion, stick-click bindings or physical
press-to-bind capture yet.

The custom map is validated independently by the launcher and native
runtime. Known GLOBALB pickup/nitro/look-back/brake/gas glyphs and
WiiText A/B/Y glyphs use that same map; analog pedals take priority
when choosing their displayed input. Alternate bindings are not all
displayed. Original shared/unverified glyphs, including X and
plus/minus, remain unchanged in custom mode. The controller diagram
is the selected physical style, not an annotated steering diagram.
Custom pause/Minus labels and right-stick instructional text may
still need in-game UI work. No original archive is edited.

Tests cover native virtual-pad remapping and artwork correspondence,
launcher validation, saved profile reload and fixed-profile isolation.
Physical controller gameplay and actual Windows artwork remain owner
test requirements.

## Physical controller capture

Rebuild wiiboot to produce nitro-pad-capture.exe beside nitro.exe.
The helper uses the same SDL3 library as the game, not XInput alone,
and needs no disc or save files. In Edit pad bindings, select an
action and click Bind by pressing input. Release buttons/triggers,
then press a supported input. Capture waits for neutral, rejects
simultaneous full presses, and exits after 12 seconds or one capture.
Cancel terminates the helper. Capture modifies the editor row only;
normal validation and explicit Save controller are still required.
Manual dropdowns remain usable without the helper. Known Xbox and
PlayStation SDL types select matching artwork; unknown types retain
the selection. This is capture-time detection, not live switching.
D-pad/stick capture and per-player assignment remain outside this
pass. Native tests exercise a real SDL virtual gamepad, and Windows
tests check the output parser. Physical Windows capture remains
unverified.

## Automatic startup input

Automatic PC input (detect on Play) is a new opt-in scheme. The
launcher asks nitro-pad-capture.exe --detect for connected SDL
gamepads before starting the game. Recognized Xbox-only or
PlayStation-only sets select that existing fixed scheme; mixed
families, unknown gamepads or devices SDL cannot open select the
generic PC pad scheme with original artwork. No connected gamepads
select the chosen keyboard fallback (Original means Arrows in
automatic mode). The original explicit modes and saved custom pad
profile remain unchanged. The automatic selection itself is saved,
not the temporary resolved scheme. The dry run always shows the
no-pad fallback without starting the helper. Missing helper, failed
initialization or timeout asks the owner to rebuild or select an
explicit scheme. Devices should be connected before Play; this is
a startup snapshot, not live hot switching.

## Split-screen source audit

Pinned WiiKit video.cpp allocates SDL gamepads into four chan_pad
slots. Keyboard mode reserves channel 0, pad mode starts at channel
0, and legacy auto merges keyboard with the first pad. Device add
and remove events update those slots, and each Classic state is
sampled separately. However, pinned wpad.cpp present(chan) returns
chan == 0 unless classic_game is enabled. Thus keyboard/Nunchuk
mode currently exposes only one guest player even if SDL has other
pads. The PC pad mode enables classic_game and is the candidate for
all-controller split-screen testing. Per-channel mixed extension
types, callback/device identity and sample layouts would need
explicit work and guest validation before mixed keyboard/pad play
can be claimed. Controller artwork and custom pad mapping remain
global to the session. No split-screen gameplay has been verified.

## Experimental mixed keyboard / controller sessions

The launcher now offers Keyboard + controllers (experimental multiplayer).
It reserves channel 0 for keyboard/mouse with the Nunchuk bridge and
uses the existing fixed PC gamepad map on channels 1 through 3. Original
keyboard fallback means Arrows; WASD and saved custom keys are available.
Original shared artwork/text is retained rather than displaying a single
device's icons for all players. Fixed and custom all-gamepad schemes and
ordinary keyboard modes remain separate. The launcher clears stale mixed
flags when starting any other scheme.

The private generated WPAD source changes channel presence, device
identity and the KPAD/WPAD sample branch only for mixed mode. The same
per-channel extension type is used by probe, callbacks, status formats
and sampling rings. Channel 0 retains keyboard gesture handling. The
pinned source is patched at count-checked anchors without editing the
upstream checkout. This does not change the retail multiplayer game
logic or renderer. Asset-free tests link the actual transformed WPAD
source with isolated hook/memory/video-state stubs and check connection
callbacks, distinct input states, device types, sample boundaries and
legacy modes. They are not a full recompilation or a race test.

To test: rebuild wiiboot, select the experimental mixed mode, connect
one controller before Play, enter multiplayer, and verify separate
sign-in, steering, braking, nitro, pause and reconnect behavior. Then
try two pads. In all-controller mode, test two pads independently as
well. No successful Windows split-screen session is claimed yet.

## Per-player local multiplayer bindings

Select Controllers (local multiplayer) for up to four gamepads, or
Keyboard + controllers (experimental multiplayer) for keyboard P1
and controller P2-P4. Player pad bindings opens the existing editor
for the selected guest slot. Profiles live in nitro_pad_p1.txt through
nitro_pad_p4.txt; missing files use default bindings. Invalid saved
profiles stop multiplayer startup, rather than silently assigning wrong
controls. The launcher clears all per-player overrides for other
schemes, and never reads the single-player custom file in multiplayer.
Each channel's map controls button actions, triggers and steering stick.

The profiles follow guest slots, not a persistent USB device identity:
connect devices in the desired order. Reconnection uses the first free
slot, as in upstream WiiKit. Artwork selection is disabled in the
player editor because the retail shared artwork cannot represent
different mappings at once. Physical capture still accepts input
from any connected pad and only edits the selected slot. This does
not reserve a device or implement per-player in-game glyphs.

CI exercises two real SDL virtual gamepads with different maps,
independent inputs and disconnects, and validates profile loading
and launch environment isolation. Actual split-screen races still
require Windows gameplay verification.

## Reconnection safeguards

When a Classic channel is observed disconnected by the guest callback
delivery path or KPAD polling, clear only its previous sample history.
A held button on the next controller in that slot can then generate a
new trigger edge instead of inheriting the old held mask. Other players'
history remains intact. A disconnect and reconnect occurring entirely
between guest observations is not covered by this sample-level guard.
The video input patch also clears the slot's motor request at physical
removal and assignment, and requests rumble stop before closing the
removed SDL gamepad. Existing channel order is unchanged.

CI now compiles the complete pinned video.cpp with the real Nitro
controller transformations, in addition to the mapping-level virtual
SDL tests and the WPAD guest-memory harness. This is a compilation
check, not a graphics execution or full native game link.

## Preview owner test (2026-12-08)

The owner reported a working mixed keyboard/controller multiplayer session,
with approximately 30 FPS and occasional stuttering. This supersedes earlier
statements that no split-screen gameplay had been verified. This is a limited
manual test, not a guarantee of other devices, all-controller sessions,
player counts or reconnect behavior.
