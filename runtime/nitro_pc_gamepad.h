#pragma once
#include "video.h"
#include "nitro_pad_bindings.h"
#include <algorithm>
#include <cmath>
#include <SDL3/SDL.h>

namespace nitro_pc_gamepad {
// Retail M03b_Controls: Classic A pickup, B nitro, Y look back, L/R brake/gas.
// A/B also serve the original guest menu actions. Keep original guest semantics.
inline ClassicState sample(SDL_Gamepad* g, float dead_zone, const nitro_pad_bindings::Map& mapping = nitro_pad_bindings::active()) {
    ClassicState s;
    if (!g || !SDL_GamepadConnected(g)) return s;
    s.connected = true;
    const auto down = [g](SDL_GamepadButton b) { return SDL_GetGamepadButton(g, b); };
    const auto axis = [g](SDL_GamepadAxis a) { return std::clamp(SDL_GetGamepadAxis(g,a)/32767.0f,-1.0f,1.0f); };
    using namespace nitro_pad_bindings;
    const float inputs[Count]={
        float(down(SDL_GAMEPAD_BUTTON_SOUTH)),float(down(SDL_GAMEPAD_BUTTON_EAST)),
        float(down(SDL_GAMEPAD_BUTTON_WEST)),float(down(SDL_GAMEPAD_BUTTON_NORTH)),
        float(down(SDL_GAMEPAD_BUTTON_START)),float(down(SDL_GAMEPAD_BUTTON_BACK)),
        std::max(0.0f,axis(SDL_GAMEPAD_AXIS_LEFT_TRIGGER)),std::max(0.0f,axis(SDL_GAMEPAD_AXIS_RIGHT_TRIGGER)),
        float(down(SDL_GAMEPAD_BUTTON_LEFT_SHOULDER)),float(down(SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER))
    };
    float values[ActionCount]{};
    for(int i=0;i<Count;++i)values[mapping.actions[i]]=std::max(values[mapping.actions[i]],inputs[i]);
    if(values[Pickup]>.15f)s.buttons|=0x0010;
    if(values[Nitro]>.15f)s.buttons|=0x0040;
    if(values[Look]>.15f)s.buttons|=0x0020;
    if(values[Pause]>.15f)s.buttons|=0x0400;
    if(values[Minus]>.15f)s.buttons|=0x1000;
    if (down(SDL_GAMEPAD_BUTTON_DPAD_UP)) s.buttons |= 0x0001;
    if (down(SDL_GAMEPAD_BUTTON_DPAD_LEFT)) s.buttons |= 0x0002;
    if (down(SDL_GAMEPAD_BUTTON_DPAD_DOWN)) s.buttons |= 0x4000;
    if (down(SDL_GAMEPAD_BUTTON_DPAD_RIGHT)) s.buttons |= 0x8000;
    s.lt=values[Brake]; s.rt=values[Gas];
    if(s.lt>.15f)s.buttons|=0x2000;
    if(s.rt>.15f)s.buttons|=0x0200;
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
    if(mapping.right_stick) { std::swap(s.lx,s.rx); std::swap(s.ly,s.ry); }
    return s;
}
}
