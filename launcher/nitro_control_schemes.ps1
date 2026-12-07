# Explicit startup control schemes. No WinForms dependency.
# IDs are persisted; display names may change without breaking the INI.
$script:nitroSchemes = [ordered]@{
    keyboard = 'Keyboard + mouse'
    xbox = 'Xbox controller'
    ps4 = 'PS4 / DualShock 4 controller'
    pc_auto = 'Generic PC gamepad'
    pc_detect = 'Automatic PC input (detect on Play)'
    pc_custom = 'Custom PC gamepad'
    pc_mixed = 'Keyboard + controllers (experimental multiplayer)'
    pc_local = 'Controllers (local multiplayer)'
    wii_classic = 'Wii Classic Controller (SDL adapter)'
    wii_remote = 'Wii Remote (keyboard/mouse emulation)'
    wii_nunchuk = 'Wii Remote + Nunchuk (emulation)'
    legacy_auto = 'Original automatic input (legacy)'
}
function Convert-NitroLegacyInput([string]$inputMode) {
    switch -CaseSensitive ($inputMode) {
        'keyboard' { return 'keyboard' }
        'pad' { return 'pc_auto' }
        'auto' { return 'legacy_auto' }
        default { throw "Invalid legacy input mode: $inputMode" }
    }
}
function Get-NitroSchemeId([string]$label) {
    foreach ($id in $script:nitroSchemes.Keys) {
        if ($script:nitroSchemes[$id] -ceq $label) { return $id }
    }
    throw "Invalid control scheme: $label"
}
function Get-NitroInputPlan([string]$scheme,[string]$profile) {
    if ($scheme -cnotin $script:nitroSchemes.Keys) { throw "Invalid control scheme: $scheme" }
    if ($profile -cnotin @('original','arrows','wasd','custom')) { throw "Invalid keyboard profile: $profile" }
    $plan = @{input='keyboard'; profile='original'; pc_gamepad='0'; wii_classic='0'; nunchuk='0'; prompts=''}
    switch -CaseSensitive ($scheme) {
        'pc_mixed' {
            $plan.profile = if ($profile -ceq 'original') {'arrows'} else {$profile}
            $plan.nunchuk='1'
            $plan.pc_gamepad='1'
            # Shared retail art remains unchanged for mixed device sessions.
        }
        'pc_detect' {
            # Unresolved/dry-run plan: safe keyboard fallback.
            $plan.profile = if ($profile -ceq 'original') {'arrows'} else {$profile}
            $plan.nunchuk='1'
            if ($plan.profile -cin @('arrows','wasd')) { $plan.prompts=$plan.profile }
        }
        'keyboard' {
            $plan.profile = $profile
            if ($profile -cne 'original') {
                $plan.nunchuk = '1'
                if ($profile -cin @('arrows','wasd')) { $plan.prompts = $profile }
            }
        }
        { $_ -cin @('xbox','ps4','pc_auto','pc_custom','pc_local') } {
            $plan.input = 'pad'; $plan.pc_gamepad = '1'
        }
        'wii_classic' {
            $plan.input = 'pad'; $plan.wii_classic = '1'
        }
        'wii_remote' { }
        'wii_nunchuk' {
            # Same known PC bridge, original console artwork/text, fixed arrows.
            $plan.profile = 'arrows'; $plan.nunchuk = '1'
        }
        'legacy_auto' { $plan.input = 'auto' }
        default { throw "Unhandled control scheme: $scheme" }
    }
    return $plan
}
function Get-NitroSchemeNote([string]$scheme,[string]$profile='original') {
    switch -CaseSensitive ($scheme) {
        'xbox' { return 'Xbox: left stick steer; RT/LT gas/brake; A accept/pickup; B back/nitro; X nitro; Y look back; Menu pause. Connect before Play. PC artwork is experimental; original assets are fallback.' }
        'ps4' { return 'PS4: left stick steer; R2/L2 gas/brake; Cross accept/pickup; Circle back/nitro; Square nitro; Triangle look back; Options pause. Connect before Play. PC artwork is experimental; original assets are fallback.' }
        'pc_custom' { return 'Custom controller: Edit pad bindings to configure buttons, pedals, steering stick and Xbox/PS4 artwork. D-pad is fixed. Accept/pickup and Back/nitro share guest actions.' }
        'pc_mixed' { return 'Experimental: keyboard/mouse player 1, SDL controllers players 2-4. Original shared game artwork retained. Select a keyboard profile; Original uses Arrows. Use Player pad bindings for separate mappings. Split-screen gameplay still needs testing.' }
        'pc_local' { return 'Local controller multiplayer: up to four SDL pads in guest channel order. Use Player pad bindings to customize each slot. Original shared artwork retained. Split-screen gameplay still needs testing.' }
        'pc_detect' { return 'Automatic PC input: detects connected controllers on Play. Xbox/PS4 artwork for matching devices; generic artwork for mixed or unknown devices. Keyboard profile is the fallback (Original uses Arrows). Restart to change devices.' }
        'pc_auto' { return 'Generic SDL gamepad: same positional mapping as Xbox/PS4. Connect before Play. Original Classic artwork remains.' }
        'wii_classic' { return 'Original Classic mapping via compatible SDL adapter: original face-button positions, L/R shoulders for gas/brake, original artwork. Physical Wii hardware not yet tested.' }
        'wii_remote' { return 'Original Wii Remote emulation using keys.txt and the mouse. Physical Wiimote motion/IR is not implemented. Original Wii artwork remains.' }
        'wii_nunchuk' { return 'Virtual Wii Remote + Nunchuk: fixed arrow-key driving, X/Alt nitro, mouse pointer. Original Wii artwork/text. Not a physical motion-controller mode.' }
        'legacy_auto' { return 'Original upstream automatic input behavior, not automatic PC controller detection or live scheme switching.' }
        'keyboard' {
            switch -CaseSensitive ($profile) {
                'original' { return 'Original Wii Remote keyboard/mouse mapping from keys.txt. Edit key bindings to view it, or select Arrows/WASD for PC controls. F11 fullscreen; Esc host pause.' }
                'arrows' { return 'Arrow keys drive; Space also brakes/drifts; X/Alt nitro; E pickup; Q look back; R reset; Tab pause. Enter/click confirm; Backspace/right click back; WASD menu selection. F11 fullscreen; Esc host pause.' }
                'wasd' { return 'WASD drive; Space also brakes/drifts; X/Alt nitro; E pickup; Q look back; R reset; Tab pause. Enter/click confirm; Backspace/right click back; arrow keys menu selection. F11 fullscreen; Esc host pause.' }
                'custom' { return 'Custom keyboard profile uses your saved bindings. Edit key bindings to view or change them. Supported PC graphics show primary keys; other prompts may remain original. Enter/click confirm; Backspace/right click back. F11 fullscreen; Esc host pause.' }
                default { throw "Invalid keyboard profile: $profile" }
            }
        }
        default { throw "Invalid control scheme: $scheme" }
    }
}

# Resolve to a concrete existing scheme without changing persisted settings.
function Resolve-NitroStartupInput($settings,[string]$detected='none') {
    $out=@{}
    foreach($key in $settings.Keys){$out[$key]=$settings[$key]}
    if ($out.control_scheme -cne 'pc_detect') { return $out }
    switch -CaseSensitive ($detected) {
        'xbox' {$out.control_scheme='xbox'}
        'ps4' {$out.control_scheme='ps4'}
        'generic' {$out.control_scheme='pc_auto'}
        'none' {
            $out.control_scheme='keyboard'
            if ($out.keyboard_profile -ceq 'original') {$out.keyboard_profile='arrows'}
        }
        default {throw 'Invalid detected controller scheme'}
    }
    return $out
}
