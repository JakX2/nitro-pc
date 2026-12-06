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
