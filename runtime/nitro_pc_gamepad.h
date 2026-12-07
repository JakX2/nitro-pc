#pragma once
#include "video.h"
#include <algorithm>
#include <cmath>
#include <SDL3/SDL.h>

namespace nitro_pc_gamepad {
// Retail M03b_Controls: Classic A pickup, B nitro, Y look back, L/R brake/gas.
// A/B also serve the original guest menu actions. Keep original guest semantics.
inline ClassicState sample(SDL_Gamepad* g, float dead_zone) {
    ClassicState s;
    if (!g || !SDL_GamepadConnected(g)) return s;
    s.connected = true;
    const auto down = [g](SDL_GamepadButton b) { return SDL_GetGamepadButton(g, b); };
    const auto axis = [g](SDL_GamepadAxis a) { return std::clamp(SDL_GetGamepadAxis(g,a)/32767.0f,-1.0f,1.0f); };
    if (down(SDL_GAMEPAD_BUTTON_SOUTH)) s.buttons |= 0x0010; // A: accept/pickup
    if (down(SDL_GAMEPAD_BUTTON_EAST) || down(SDL_GAMEPAD_BUTTON_WEST)) s.buttons |= 0x0040; // B: back/nitro, X alias
    if (down(SDL_GAMEPAD_BUTTON_NORTH)) s.buttons |= 0x0020; // Y: look back
    if (down(SDL_GAMEPAD_BUTTON_START)) s.buttons |= 0x0400; // Plus
    if (down(SDL_GAMEPAD_BUTTON_BACK)) s.buttons |= 0x1000; // Minus (guest-specific)
    if (down(SDL_GAMEPAD_BUTTON_DPAD_UP)) s.buttons |= 0x0001;
    if (down(SDL_GAMEPAD_BUTTON_DPAD_LEFT)) s.buttons |= 0x0002;
    if (down(SDL_GAMEPAD_BUTTON_DPAD_DOWN)) s.buttons |= 0x4000;
    if (down(SDL_GAMEPAD_BUTTON_DPAD_RIGHT)) s.buttons |= 0x8000;
    s.lt = std::max(0.0f, axis(SDL_GAMEPAD_AXIS_LEFT_TRIGGER));
    s.rt = std::max(0.0f, axis(SDL_GAMEPAD_AXIS_RIGHT_TRIGGER));
    if (down(SDL_GAMEPAD_BUTTON_LEFT_SHOULDER)) s.lt = 1.0f;
    if (down(SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER)) s.rt = 1.0f;
    if (s.lt > 0.15f) s.buttons |= 0x2000; // Classic L brake
    if (s.rt > 0.15f) s.buttons |= 0x0200; // Classic R gas
    // std::clamp does not sanitize NaN; malformed Dead Zone settings
    // must not publish non-finite stick coordinates to the guest.
    const float dz = std::isfinite(dead_zone) ? std::clamp(dead_zone,0.0f,0.95f) : 0.15f;
    const auto stick = [&](SDL_GamepadAxis ax, SDL_GamepadAxis ay, float& x, float& y) {
        x = axis(ax); y = -axis(ay);
        const float m = std::hypot(x,y);
        const float k = m <= dz ? 0.0f : std::min(1.0f,(m-dz)/(1.0f-dz))/m;
        x *= k; y *= k;
    };
    stick(SDL_GAMEPAD_AXIS_LEFTX,SDL_GAMEPAD_AXIS_LEFTY,s.lx,s.ly);
    stick(SDL_GAMEPAD_AXIS_RIGHTX,SDL_GAMEPAD_AXIS_RIGHTY,s.rx,s.ry);
    return s;
}
}
