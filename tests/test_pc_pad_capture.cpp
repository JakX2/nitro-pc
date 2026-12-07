#include "nitro_pad_capture.h"
#include <cassert>
#include <cstring>

int main() {
    using namespace nitro_pad_capture;
    Gate gate;
    std::array<float,Count> v{};
    v[South]=1;
    assert(gate.sample(v)==-1);
    v={};for(int i=0;i<5;++i)assert(gate.sample(v)==-1);
    v[LT]=.3f;assert(gate.sample(v)==-1);
    v[LT]=.8f;assert(gate.sample(v)==LT);
    v[South]=1;assert(gate.sample(v)==-1);
    v[LT]=0;assert(gate.sample(v)==-1);
    v={};for(int i=0;i<5;++i)assert(gate.sample(v)==-1);
    v[RB]=1;assert(gate.sample(v)==RB);
    assert(!std::strcmp(artwork(SDL_GAMEPAD_TYPE_PS4),"ps4"));
    assert(!std::strcmp(artwork(SDL_GAMEPAD_TYPE_XBOXONE),"xbox"));
    assert(!std::strcmp(artwork(SDL_GAMEPAD_TYPE_UNKNOWN),"unknown"));
    Detection found;
    assert(!std::strcmp(found.scheme(),"none")&&found.count==0);
    found.add(SDL_GAMEPAD_TYPE_PS4);found.add(SDL_GAMEPAD_TYPE_PS5);
    assert(!std::strcmp(found.scheme(),"ps4")&&found.count==2);
    found.add(SDL_GAMEPAD_TYPE_XBOXONE);assert(!std::strcmp(found.scheme(),"generic"));
    Detection xbox;xbox.add(SDL_GAMEPAD_TYPE_XBOX360);assert(!std::strcmp(xbox.scheme(),"xbox"));
    xbox.add(SDL_GAMEPAD_TYPE_UNKNOWN);assert(!std::strcmp(xbox.scheme(),"generic"));
    assert(SDL_Init(SDL_INIT_GAMEPAD));
    SDL_VirtualJoystickDesc d{};SDL_INIT_INTERFACE(&d);
    d.type=SDL_JOYSTICK_TYPE_GAMEPAD;d.naxes=SDL_GAMEPAD_AXIS_COUNT;d.nbuttons=SDL_GAMEPAD_BUTTON_COUNT;
    d.axis_mask=(1u<<SDL_GAMEPAD_AXIS_COUNT)-1;d.button_mask=(1u<<SDL_GAMEPAD_BUTTON_COUNT)-1;
    auto id=SDL_AttachVirtualJoystick(&d);assert(id);
    auto* g=SDL_OpenGamepad(id);assert(g);
    auto* j=SDL_GetGamepadJoystick(g);
    assert(SDL_SetJoystickVirtualAxis(j,SDL_GAMEPAD_AXIS_LEFT_TRIGGER,-32768));
    assert(SDL_SetJoystickVirtualAxis(j,SDL_GAMEPAD_AXIS_RIGHT_TRIGGER,-32768));
    SDL_UpdateJoysticks();
    Gate real;
    for(int i=0;i<5;++i)assert(real.sample(read(g))==-1);
    assert(SDL_SetJoystickVirtualButton(j,SDL_GAMEPAD_BUTTON_WEST,true));
    SDL_UpdateJoysticks();assert(real.sample(read(g))==West);
    assert(SDL_SetJoystickVirtualButton(j,SDL_GAMEPAD_BUTTON_WEST,false));
    assert(SDL_SetJoystickVirtualAxis(j,SDL_GAMEPAD_AXIS_RIGHT_TRIGGER,32767));
    SDL_UpdateJoysticks();assert(real.sample(read(g))==RT);
    SDL_DetachVirtualJoystick(id);SDL_CloseGamepad(g);SDL_Quit();
}
