# PC controller artwork, first pass

Selected Xbox/PS4 and fixed keyboard presets now use original procedural
grayscale illustrations and button icons. They are drawn at the original
128x128 and 32x32 texture resolutions to match Nitro's existing frontend.
No downloaded artwork, original game files, or modified game archive is
distributed. References supplied by the owner were used for physical
controller layout only.

The launcher sets NITRO_PC_ART=xbox|ps4|keyboard according to the explicit
scheme. The keyboard overlay requires the fixed arrows/wasd preset and
Nunchuk bridge. Custom bindings, original keyboard, generic gamepad,
legacy automatic input and Wii modes keep original art. Art follows the
startup selection, not SDL brand autodetection or individual player
devices. Mixed controller multiplayer graphics remain unqualified.

## Verified retail texture targets

- FRONTEND/AptScreens/library/StateManager/StateManagerComponent.bin:
  841472 bytes, SHA256
  62b2fc090eb62acce78a5e4abe1c524b38d62635fdd67aae6b1868b0598a33c3.
  Classic 0x5db9841c and Nunchuk 0x76cacdd9 are the shared device
  illustrations. PC pads replace only Classic; keyboard replaces only
  Nunchuk.
- FRONTEND/AptScreens/library/WiiText.bin: 59776 bytes, SHA256
  1a4bbb93e85e8d90d84a96b38e96ca0a81ca79ff86da81cf81ce9ab6f36c1c72.
  Classic a,b,x,y glyphs receive uppercase Xbox or PlayStation symbols.
  Fixed keyboard profiles receive Enter, Backspace, R and Tab keycaps
  at the verified Remote A/B/minus/plus slots. Shared plus/minus glyphs
  retain original appearance in PC pad mode. Other symbols are untouched.

The archive chunk tables contain paired CI8 and CMPR textures. The
first has an IA8 palette, tiled 8x4 indexed color. Alpha uses big-endian
RGB565 CMPR endpoints and four 4x4 blocks per 8x8 tile. The replacement
keeps sizes, offsets and metadata intact. Full size and FNV-1a fingerprints
must match before activation. Both archives must pass or both overlays
are discarded. The original extracted files are read-only.

The new art replaces shared texture slots, not the underlying APT
scripts or game actions. Some prompts and the original control-scheme
names may remain Wii-specific. In particular Classic X is not a new
separate game action; the existing PC Square/X alias still emits
Classic B (nitro). Do not advertise complete dynamic prompt support.
Custom key glyph generation, shoulder/trigger icons, a full action
diagram with labels and correct per-player mixed device artwork are
remaining work.

## Validation

Exact committed header Git blob 15db2968b0c6ef7edfa3e25a1386f288cb686618
compiled using Clang C++17 -Wall -Wextra -Werror with ASan and UBSan.
All three modes passed preparation against the actual owner-private
retail files, partial reads, fingerprint rejection, Wii mode rejection
and unchanged bytes outside the selected diagram slots. Independent
Python decoding confirmed all three color/alpha outputs and unchanged
bytes outside the four selected glyph slots. The preview is decoded
texture data, not a game screenshot. No Windows link, APT rendering,
sign-in, controls-screen or gameplay test was performed in this round.

Rebuild the existing native executable (target wiiboot) after pulling.
Choose Keyboard + mouse with arrows/wasd, Xbox or PS4 in Nitro Launcher.
The stderr startup log should print 'nitro input: PC artwork (keyboard)'
(or xbox/ps4). Verify player sign-in, menu buttons, Options/Controls and
pause screen. Original Wii modes should retain original graphics. If
any art is wrong, use Generic PC gamepad or the previous keyboard build
for comparisons, or set NITRO_PC_ART=off when launching directly.


## Controls-screen GLOBALB follow-up

Owner screenshots confirmed the earlier WiiText menu Enter/Backspace
icons and English keyboard action text, but the Options/Controls
screen still showed a Nunchuk and original A/B/Z/shake/C glyphs.

The retail GLOBAL/GLOBALB.BUN file (3411740 bytes, SHA256
223ebc98c1763dedceb4eb0c69fdc3806bd5e0a70082bf588e8f7c822f3d99cc)
contains the named CTRL_NUNCHUK, CTRL_CLASSIC and action textures.
Its first texture group uses 128x128 CI8 diagrams. The button group
uses 32x32 CI4 textures; both have RGB5A3 palettes and no separate
APT alpha texture. Original atlas entries were decoded and identified
by name, offsets and their actual appearance, including the misleading
names CROSS (Remote A), TRIANGLE (Remote B), R1 (Nunchuk Z) and
L1 (Nunchuk C). The selected PC mode now replaces:

- Arrows/WASD: CTRL_NUNCHUK with keyboard/mouse, A with Up/W, B
  with Down/S, Z with E, shake with X, C with Q.
- Xbox/PS4: CTRL_CLASSIC with the selected controller, Classic
  A/B/X/Y with corresponding PC glyphs, Classic L/R with LT/RT or L2/R2.
- Keyboard menu navigation: the exact verified WiiText DPAD slot
  (palette 0x2d80, color 0x6580) becomes the I/J/K/L key cluster.

The shared artwork follows the startup selection, not the current
APT page. Other control diagrams browsed during a PC session may
still reuse shared PC glyphs; original console profiles remain
unmodified. These are fixed preset graphics, not context-aware or
custom-key artwork. Original text/glyphs not explicitly mapped are
preserved. The actual PC pad nitro alias still maps X/Square to
Classic B; its B/Circle glyph is intentional.

GLOBALB is also stored as GlobalB.lzc, a JDLZ v2 archive. Independent
decompression verified it produces the raw BUN byte-for-byte.
Both load routes are supported without recompression, disc layout
changes or modification of owner files. The raw route uses a
fingerprinted private read overlay. The compressed route preserves
the retail JLZ function at 8022F700, captures its output address
and applies the same overlay only after the native decoder returns
the expected size. Destination is checked against mapped MEM1/MEM2,
and the entire output fingerprint must match. The translated function
fingerprint is 5ad434f9eafc69ad27d306e48cdc43ab86a6e11959ce853e4c2875b53cbba986.
A mismatch fails configuration, rather than editing unknown code.

Validation: exact header blob 05da757d767733720ba5c8fedd43a807f76b1d0a
and CMake blob f96ed86cc235a4b566d51629e8b4882c5f63543b checked
locally. CMake accepted the privately reconstructed JLZ function
and compiled its replacement with pinned WiiKit headers. An isolated
ASan/UBSan test executed the actual translated decoder using the
owner-private compressed archive, with the three header words
converted to guest order, mapped guest RAM, stubs for the original
overlapping byte-copy and register-save helpers, and no interrupts.
All four PC modes produced byte-for-byte expected overlays; disabled
mode matched original output; the return size, stack, LR and 16-byte
output canary were unchanged. All bytes outside selected texture
ranges remained original; malformed archive fingerprints, partial
reads and the additional navigation glyph were checked. This is
not a full game boot or Windows build. The independent Python decoder
visually checked the generated textures. The standalone
tests/test_pc_global_art.cpp exercises raw archive safety; it needs
private GLOBALB.BUN and WiiText.bin files.

Rebuild the existing wiiboot target. Test Options/Controls, player
sign-in, menu navigation, and the original Wii modes. A runtime
'nitro input: GLOBALB controls artwork (..., JDLZ)' message confirms
the actual compressed output was patched; the 'disc' message indicates
a raw overlay was prepared, not necessarily that the raw archive was
consumed. If the screen is unchanged, send the startup log and
screenshots. No claim of complete device-specific graphics or
Windows in-game validation yet.

## Custom keyboard artwork (primary key pass)

The launcher now validates the saved custom key file and supplies seven
primary SDL key names (gas, brake, pickup, nitro, look back, reset,
pause) plus an I/J/K/L navigation flag. The runtime validates the
serialized values again. In custom mode the known GLOBALB controls
slots show primary bindings; WiiText reset/pause keycaps also follow
the saved map, and menu accept/back retain Enter/Backspace. Unbound
optional actions show a dash. Long key names use compact labels:
SPC, LSH/RSH, LCTL/RCTL, LALT/RALT, KP0–KP9, KENT, PGUP/PGDN,
M1–M5, etc. I/J/K/L artwork is applied only when those are the actual
primary D-pad bindings; otherwise the original directional glyph is
retained. Shared English action and tutorial text uses neutral wording
instead of claiming fixed preset keys. Other localized text and
unverified UI slots remain original. Primary labels do not enumerate
alternate keys. The original, fixed arrows/WASD and PC controller
paths are unchanged. No live scheme switching or per-player artwork.

The custom editor starts from the selected fixed preset rather than
silently loading the last custom file; select Custom to edit saved
bindings. Existing files are not changed until saved. The custom
profile is activated only for an existing, validated custom file.
Missing or invalid data cannot generate arbitrary keycaps; runtime
artwork falls back on invalid serialization or archive fingerprints.

Asset-free CI covers the custom serialization, keycap generation and
both texture encoder boundaries. Actual retail asset matching and
Windows in-game appearance still require owner validation.

Custom PC gamepad artwork uses the same validated physical-button map as
input. See [custom gamepad bindings](pc-gamepad.md#custom-pc-gamepad)
for supported slots, primary labels and limitations.

## Pause, Minus and steering indicators

The previously verified shared WiiText plus/minus slots now show
Menu/View or OPT/SHR for fixed Xbox/PS4 profiles and the assigned
primary input in custom gamepad mode. A remapped face button or trigger
uses its own symbol; an unassigned Minus shows a dash. The custom
controller diagram has a contrasting ring around the selected steering
stick in both StateManager and GLOBALB. Fixed controller diagrams are
unchanged. No new archive offsets were inferred. Other shared glyphs
and right-stick instructional text are not rewritten; the ring is an
indicator, not a new game action. Original Wii modes remain unchanged.

Synthetic asset-free tests compare the real patch helper output at all
six known WiiText slots against separately encoded expected bytes,
including untouched areas, and verify that the stick indicator only
changes pixels within its bounding box. Full private archive and Windows
visual testing are still needed.

## Fixed keyboard navigation glyph update

The fixed Arrows profile now renders a W/A/S/D navigation cluster;
the fixed WASD profile renders up/left/down/right arrows in the
same verified WiiText DPAD slot. Custom artwork's final serialized
field is now a layout selector: 0 original, 1 IJKL (legacy), 2 WASD,
3 arrows. Other custom arrangements retain the original directional
glyph. Saved custom key files are untouched; there are no new texture
offsets. The asset-free regression checks distinct encoded clusters,
visible labels, and unchanged bytes outside the known slot. The
actual Windows menu appearance remains to be verified.

## Title and race-results prompt follow-up

The owner confirmed the PS4 preset completed a race, but the title
still said "Press the A Button to continue" and the results Restart
icon showed the original circled Minus. The original owner-private
retail English_Global.bin, WiiText.bin and GLOBALB.BUN were retrieved
and checked against the existing full fingerprints. The title key
0x5dd496d8 contains exactly the original title sentence. The controller
title overlay now uses the primary physical input assigned to guest
Classic A/Pickup, without applying keyboard tutorial edits. Fixed
PS4 displays "Press X to continue"; Xbox displays "Press A to
continue"; keyboard displays "Press Enter to continue". Custom pad
title text follows the saved confirm binding.

The separate FEng results frontend is in GLOBAL/POSTRACE.bun
(FePostRaceResults.fng). GLOBALB's named CLASSIC_MINUS 32x32 CI4
texture, decoded from its actual retail metadata, is the white
circled Minus at palette 0x25dc00 and pixel data 0x27b400.
Both raw and decompressed GLOBALB paths now patch this slot using R
for fixed keyboard, SHR/VIEW for fixed PS4/Xbox, or the actual
primary custom Minus/reset mapping. The already patched WiiText
slot is unchanged. This is a shared texture substitution; no FEng
script changes, new button actions or physics changes. Asset-free
tests cover exact title replacement and restart texture write
boundaries. The owner-private raw archive regression includes the
additional slot. The updated results screen still requires actual
Windows visual verification. Continue prompts using shared gas/
accept textures outside these verified slots may remain imperfect.

## Keyboard-specific race-results follow-up

The owner verified the PS4 Restart and Continue glyphs in a completed
Windows race. A subsequent keyboard race still displayed the original
Minus and the primary accelerator key as Continue.

Retail GLOBALB contains another byte-identical Minus image, named R2
(texture metadata name at 0x256e0d, CI4 palette 0x25a600, pixels
0x260a00). The keyboard profile now patches both this Remote/Nunchuk
slot and CLASSIC_MINUS. Custom keyboard Restart follows the configured
Minus binding.

CROSS is genuinely shared by the FEng Continue prompt and the APT
Controls accelerator icon. To separate them, the exact retail
M03b_Controls.const (3874 bytes, FNV-1a 3ec8ba45cf25af5b) is overlaid
in memory. Its big-endian constant pointer at 0x30c originally points
to CROSS (0xacc); it is redirected to the existing CLASSIC_R name
(0xa40). No string, file size, or archive offset changes. When the
verified constant table is available, keyboard GLOBALB uses CROSS for
Enter and CLASSIC_R for the primary accelerator key. The inactive
Classic controls page therefore also displays the keyboard accelerator
glyph while a keyboard PC profile is active. Original Wii and PC
controller modes are unchanged. If the constant is unavailable the
shared accelerator glyph is retained instead of attempting the redirect.

The owner-private originals were inspected to verify the two identical
Minus images and the APT pointer/string offsets. Synthetic tests cover
the exact changed ranges, keyboard-only mode and pointer validation.
The optional third asset argument to test_pc_global_art exercises the
real constant alongside the original GLOBALB and WiiText files. The
new overlay is not yet verified by a Windows race or Controls screen.
