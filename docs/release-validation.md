# Windows preview release validation

This is a manual acceptance checklist, **not completed test results**.
The public CI suite does not contain retail game files and cannot
replace Windows gameplay validation. Keep original assets, generated
translations, private logs and NAND data out of public releases.

## 1. Update and retain a rollback build

For the existing owner layout, in MSYS2 CLANG64:

```sh
cd ~/nitro-pc
git status --short
git pull --ff-only
git rev-parse --short HEAD
backup="/c/Nitro/preview-backup-$(date +%Y%m%d-%H%M%S)"
mkdir "$backup"
cp /c/Nitro/build-release/build/nitro.exe "$backup/"
if [ -f /c/Nitro/build-release/build/nitro-pad-capture.exe ]; then
    cp /c/Nitro/build-release/build/nitro-pad-capture.exe "$backup/"
fi
cmake -S /c/Nitro/build-release/generated -B /c/Nitro/build-release/build
cmake --build /c/Nitro/build-release/build --target wiiboot --parallel 8
```

Stop if the checkout contains conflicting local changes or if any
command fails. Do not delete the working generated sources or repeat
the fresh-build wrapper over an existing directory. Record the old
and new Git revisions; a binary backup alone does not roll back
launcher scripts or profile formats. Back up private NAND and INI
files separately with the game closed before testing save behavior.

For a fresh build, follow [native-build.md](native-build.md) instead.
Verify that both executables exist in the build output and can find
the matching SDL3 DLL. Launch through Nitro Launcher.cmd.

## 2. Required single-player acceptance

Start with the existing known working graphics/audio settings. Run at
1x internal resolution and the existing conservative queue setting
before changing performance variables.

| Test | Expected outcome | Result |
| --- | --- | --- |
| Boot and sign-in | Frontend opens; no crash or hang | Not run |
| Arrows | Steer, gas, brake/drift, pickup, nitro, look back, reset and pause work | Not run |
| WASD | Same actions and matching keycaps | Not run |
| Custom keyboard | Capture a key, save, reopen editor, launch and verify action and primary prompt | Not run |
| Xbox or PS4 | Independent sticks, analog triggers, face buttons, menu accept/back and pause | Not run |
| Custom controller | Press-to-bind, save, restart, verify remapped action and icon | Not run |
| Automatic detection | Recognized controller with matching art; no-pad keyboard fallback | Not run |
| Complete race | Start, finish, results, return to menu | Not run |
| Save and reload | Profile progress survives restart | Not run |
| Audio | Music and sound effects remain audible without new reproducible faults | Not run |
| Display | Fullscreen/window toggle and selected resolution work | Not run |
| Exit | Game exits and launcher becomes usable again; logs complete | Not run |

For artwork, inspect Options/Controls, sign-in, pause, menu navigation
and race hints. Confirm actual bindings match the displayed primary
key. Record remaining Wii-only or shared prompts with screenshots.
Do not claim every UI texture is replaced.

For controller disconnect tests, release held inputs, unplug, reconnect,
then verify no stuck acceleration/nitro, a fresh button press and no
unexpected vibration. Repeat with two controllers to check independent
inputs. Reconnect still follows the first free guest slot.

## 3. Experimental multiplayer acceptance

Test separately from the required single-player path; failure here
means multiplayer remains explicitly experimental.

- Two controllers: join two players, verify separate actions, complete
  a split-screen race and return to menu.
- Mixed mode: keyboard player one, controller player two. Repeat the
  same sequence. Test pause and reconnect without affecting the other
  player's input state.
- Per-player bindings: deliberately use different mappings, verify
  each is applied to the intended channel. Connect in desired order.
- Original shared artwork is expected in these multiplayer profiles.
  Do not advertise independent device-specific in-game prompts.

## 4. Record evidence

For every failed test record commit, GPU/driver, Windows version,
controller model and connection type, active control scheme, keyboard
profile, resolution, scale, queue setting, and reproducible steps.
Keep the corresponding stdout/stderr logs and screenshots privately;
review before sharing. Note whether the same behavior occurs with the
previous known-good build. Do not change working audio settings merely
to chase a historical observation.

## 5. Preview release gate

- Latest CI succeeds, including patched runtime compilation.
- Required single-player acceptance passes on the target Windows build.
- A clean build from private retail data is demonstrated or documented
  as still unverified, with pinned toolchain and exact reproduction steps.
- Remaining limitations are listed in README and release notes.
- No copyrighted retail data or generated game code is included.
- Owner explicitly approves the release tag and any permitted artifacts.

No actual Windows gameplay, fresh build, release creation or binary
distribution is implied by this document.
