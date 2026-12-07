#pragma once
#include "nitro_pad_bindings.h"
#include <SDL3/SDL.h>
#include <array>

namespace nitro_pad_capture {
using namespace nitro_pad_bindings;
inline std::array<float,Count> read(SDL_Gamepad* g) {
    const auto b=[g](SDL_GamepadButton v){return float(SDL_GetGamepadButton(g,v));};
    const auto a=[g](SDL_GamepadAxis v){return SDL_GetGamepadAxis(g,v)/32767.0f;};
    return {b(SDL_GAMEPAD_BUTTON_SOUTH),b(SDL_GAMEPAD_BUTTON_EAST),
        b(SDL_GAMEPAD_BUTTON_WEST),b(SDL_GAMEPAD_BUTTON_NORTH),
        b(SDL_GAMEPAD_BUTTON_START),b(SDL_GAMEPAD_BUTTON_BACK),
        a(SDL_GAMEPAD_AXIS_LEFT_TRIGGER),a(SDL_GAMEPAD_AXIS_RIGHT_TRIGGER),
        b(SDL_GAMEPAD_BUTTON_LEFT_SHOULDER),b(SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER)};
}
// Require a neutral interval, then exactly one pressed input. A chord
// disarms until all controls are released again.
struct Gate {
    unsigned neutral=0;
    int sample(const std::array<float,Count>& v) {
        bool released=true;
        int pressed=-1, count=0;
        for(int i=0;i<Count;++i) {
            if(v[i]>.15f)released=false;
            if(v[i]>.65f){pressed=i;++count;}
        }
        if(released){if(neutral<5)++neutral;return -1;}
        if(neutral<5){neutral=0;return -1;}
        if(count>1){neutral=0;return -1;}
        return count==1?pressed:-1;
    }
};
inline const char* artwork(SDL_GamepadType type) {
    switch(type) {
        case SDL_GAMEPAD_TYPE_PS3: case SDL_GAMEPAD_TYPE_PS4: case SDL_GAMEPAD_TYPE_PS5: return "ps4";
        case SDL_GAMEPAD_TYPE_XBOX360: case SDL_GAMEPAD_TYPE_XBOXONE: return "xbox";
        default: return "unknown";
    }
}
struct Detection {
    unsigned count=0;
    bool xbox=false, ps=false, unknown=false;
    void add(SDL_GamepadType type) {
        ++count;
        const std::string art=artwork(type);
        xbox|=art=="xbox";ps|=art=="ps4";unknown|=art=="unknown";
    }
    const char* scheme() const {
        if(!count)return "none";
        if(unknown||(xbox&&ps))return "generic";
        return ps?"ps4":"xbox";
    }
};
}
