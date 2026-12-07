#include "nitro_pc_gamepad.h"
#include <cassert>
#include <cstdio>

int main() {
    using namespace nitro_pad_bindings;
    assert(for_channel(0).actions[South]==Pickup);
    assert(for_channel(1).actions[South]==Nitro&&for_channel(1).right_stick);
    assert(for_channel(2).actions[South]==Pickup&&!for_channel(2).right_stick); // invalid override
    assert(for_channel(3).actions[South]==Pickup);
    assert(&for_channel(-1)==&active()&&&for_channel(4)==&active());
    assert(SDL_Init(SDL_INIT_GAMEPAD));
    SDL_VirtualJoystickDesc d{};SDL_INIT_INTERFACE(&d);
    d.type=SDL_JOYSTICK_TYPE_GAMEPAD;d.naxes=SDL_GAMEPAD_AXIS_COUNT;d.nbuttons=SDL_GAMEPAD_BUTTON_COUNT;
    d.axis_mask=(1u<<SDL_GAMEPAD_AXIS_COUNT)-1;d.button_mask=(1u<<SDL_GAMEPAD_BUTTON_COUNT)-1;
    auto a=SDL_AttachVirtualJoystick(&d),b=SDL_AttachVirtualJoystick(&d);
    assert(a&&b&&a!=b);
    auto* p=SDL_OpenGamepad(a);auto* q=SDL_OpenGamepad(b);
    assert(p&&q);
    for(auto* g:{p,q}) {
        auto* j=SDL_GetGamepadJoystick(g);
        assert(SDL_SetJoystickVirtualAxis(j,SDL_GAMEPAD_AXIS_LEFT_TRIGGER,-32768));
        assert(SDL_SetJoystickVirtualAxis(j,SDL_GAMEPAD_AXIS_RIGHT_TRIGGER,32767));
        assert(SDL_SetJoystickVirtualAxis(j,SDL_GAMEPAD_AXIS_LEFTX,32767));
        assert(SDL_SetJoystickVirtualButton(j,SDL_GAMEPAD_BUTTON_SOUTH,true));
    }
    SDL_UpdateJoysticks();
    auto p1=nitro_pc_gamepad::sample(p,.15f,for_channel(0));
    auto p2=nitro_pc_gamepad::sample(q,.15f,for_channel(1));
    assert(p1.connected&&p2.connected);
    assert(p1.buttons==0x210&&p1.rt==1&&p1.lx>.99f);
    assert(p2.buttons==0x2040&&p2.lt==1&&p2.lx==0&&p2.rx>.99f);
    assert(SDL_SetJoystickVirtualButton(SDL_GetGamepadJoystick(p),SDL_GAMEPAD_BUTTON_SOUTH,false));
    SDL_UpdateJoysticks();
    assert(nitro_pc_gamepad::sample(p,.15f,for_channel(0)).buttons==0x200);
    assert(nitro_pc_gamepad::sample(q,.15f,for_channel(1)).buttons==0x2040);
    assert(SDL_DetachVirtualJoystick(a));SDL_UpdateJoysticks();
    assert(!nitro_pc_gamepad::sample(p,.15f,for_channel(0)).connected);
    assert(nitro_pc_gamepad::sample(q,.15f,for_channel(1)).connected);
    SDL_DetachVirtualJoystick(b);SDL_CloseGamepad(p);SDL_CloseGamepad(q);SDL_Quit();
    std::puts("Independent SDL gamepads with per-channel maps passed");
}
