// Run with the pinned WiiKit video.h and SDL3 headers/library.
// Use a real SDL virtual gamepad; no original game data or physical pad needed.
#include "nitro_pc_gamepad.h"
#include <cassert>
#include <cstdio>
#include <limits>
int main(){
    assert(SDL_Init(SDL_INIT_GAMEPAD));
    SDL_VirtualJoystickDesc d{}; SDL_INIT_INTERFACE(&d);
    d.type=SDL_JOYSTICK_TYPE_GAMEPAD; d.naxes=SDL_GAMEPAD_AXIS_COUNT; d.nbuttons=SDL_GAMEPAD_BUTTON_COUNT;
    d.button_mask=(1u<<SDL_GAMEPAD_BUTTON_COUNT)-1; d.axis_mask=(1u<<SDL_GAMEPAD_AXIS_COUNT)-1; d.name="Nitro virtual pad";
    auto id=SDL_AttachVirtualJoystick(&d); assert(id); auto*g=SDL_OpenGamepad(id); assert(g); auto*j=SDL_GetGamepadJoystick(g);
    auto axis=[&](SDL_GamepadAxis a,Sint16 v){assert(SDL_SetJoystickVirtualAxis(j,a,v));};
    auto btn=[&](SDL_GamepadButton b,bool v){assert(SDL_SetJoystickVirtualButton(j,b,v));};
    auto sample=[&](){SDL_UpdateJoysticks();return nitro_pc_gamepad::sample(g,.15f);};
    axis(SDL_GAMEPAD_AXIS_LEFT_TRIGGER,-32768);axis(SDL_GAMEPAD_AXIS_RIGHT_TRIGGER,-32768);
    auto s=sample();assert(s.connected && !s.buttons && s.lt==0 && s.rt==0);
    const struct {SDL_GamepadButton b; unsigned mask;} cases[]={{SDL_GAMEPAD_BUTTON_SOUTH,0x10},{SDL_GAMEPAD_BUTTON_EAST,0x40},{SDL_GAMEPAD_BUTTON_WEST,0x40},{SDL_GAMEPAD_BUTTON_NORTH,0x20},{SDL_GAMEPAD_BUTTON_START,0x400},{SDL_GAMEPAD_BUTTON_BACK,0x1000},{SDL_GAMEPAD_BUTTON_DPAD_UP,1},{SDL_GAMEPAD_BUTTON_DPAD_LEFT,2},{SDL_GAMEPAD_BUTTON_DPAD_DOWN,0x4000},{SDL_GAMEPAD_BUTTON_DPAD_RIGHT,0x8000},{SDL_GAMEPAD_BUTTON_LEFT_SHOULDER,0x2000},{SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER,0x200}};
    for(auto c:cases){btn(c.b,true);assert(sample().buttons==c.mask);btn(c.b,false);assert(!sample().buttons);}
    axis(SDL_GAMEPAD_AXIS_RIGHT_TRIGGER,0);s=sample();assert(s.rt>.49f&&s.rt<.51f&&(s.buttons&0x200));
    axis(SDL_GAMEPAD_AXIS_LEFT_TRIGGER,32767);s=sample();assert(s.lt==1.0f&&(s.buttons&0x2000));
    axis(SDL_GAMEPAD_AXIS_LEFTX,2000);assert(sample().lx==0);axis(SDL_GAMEPAD_AXIS_LEFTX,32767);assert(sample().lx>.99f);
    axis(SDL_GAMEPAD_AXIS_LEFTY,-32768);s=sample();assert(s.ly>.7f&&s.lx>.7f&&std::hypot(s.lx,s.ly)<1.001f);
    // Invalid configuration must not poison either stick with NaN.
    axis(SDL_GAMEPAD_AXIS_LEFTX,0); axis(SDL_GAMEPAD_AXIS_LEFTY,0);
    axis(SDL_GAMEPAD_AXIS_RIGHTX,0); axis(SDL_GAMEPAD_AXIS_RIGHTY,0);
    SDL_UpdateJoysticks();
    for(float dz:{std::numeric_limits<float>::quiet_NaN(),std::numeric_limits<float>::infinity(),-std::numeric_limits<float>::infinity(),-1.0f,1.0f}) {
        s=nitro_pc_gamepad::sample(g,dz);
        assert(s.lx==0 && s.ly==0 && s.rx==0 && s.ry==0);
    }
    axis(SDL_GAMEPAD_AXIS_RIGHTX,32767); SDL_UpdateJoysticks();
    s=nitro_pc_gamepad::sample(g,std::numeric_limits<float>::quiet_NaN());
    assert(s.rx>.99f && s.ry==0);
    // Releasing either of two nitro aliases must leave the other active.
    btn(SDL_GAMEPAD_BUTTON_EAST,true); btn(SDL_GAMEPAD_BUTTON_WEST,true);
    assert(sample().buttons&0x40);
    btn(SDL_GAMEPAD_BUTTON_EAST,false); assert(sample().buttons&0x40);
    btn(SDL_GAMEPAD_BUTTON_WEST,false); assert(!(sample().buttons&0x40));
    // Simultaneous steering, gas, brake, and nitro are allowed.
    axis(SDL_GAMEPAD_AXIS_LEFTX,-32768); btn(SDL_GAMEPAD_BUTTON_EAST,true);
    s=sample(); assert(s.lx<-.99f && (s.buttons&0x2240)==0x2240);
    // Custom mapping swaps A/B, LT/RT and steering stick. Alternate buttons
    // are still OR'd and analog pedals preserve full travel.
    using namespace nitro_pad_bindings;
    Map mapping;
    assert(parse("2123457667|R",mapping));
    assert(primary(mapping,Gas)==LT && primary(mapping,Brake)==RT);
    assert(primary(mapping,Pickup)==East && primary(mapping,Nitro)==South);
    assert(!parse("0000000000|L",mapping));
    assert(!parse("2123457669|R",mapping));
    assert(!parse("2123457667|X",mapping));
    assert(mapping.right_stick && mapping.actions[South]==Nitro);
    btn(SDL_GAMEPAD_BUTTON_EAST,false);
    axis(SDL_GAMEPAD_AXIS_LEFT_TRIGGER,-32768); axis(SDL_GAMEPAD_AXIS_RIGHT_TRIGGER,-32768);
    axis(SDL_GAMEPAD_AXIS_LEFTX,0); axis(SDL_GAMEPAD_AXIS_RIGHTX,32767);
    SDL_UpdateJoysticks();
    auto custom=[&](){SDL_UpdateJoysticks();return nitro_pc_gamepad::sample(g,.15f,mapping);};
    s=custom();assert(s.buttons==0 && s.lx>.99f && s.rx==0);
    btn(SDL_GAMEPAD_BUTTON_SOUTH,true);assert(custom().buttons==0x40);
    btn(SDL_GAMEPAD_BUTTON_EAST,true);assert(custom().buttons==0x50);
    btn(SDL_GAMEPAD_BUTTON_SOUTH,false);assert(custom().buttons==0x10);
    btn(SDL_GAMEPAD_BUTTON_EAST,false);
    axis(SDL_GAMEPAD_AXIS_LEFT_TRIGGER,0);s=custom();assert(s.rt>.49f&&s.rt<.51f&&(s.buttons&0x200)&&s.lt==0);
    axis(SDL_GAMEPAD_AXIS_RIGHT_TRIGGER,32767);s=custom();assert(s.lt==1.0f&&(s.buttons&0x2000));
    btn(SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER,true);assert(custom().rt==1.0f);
    btn(SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER,false);assert(custom().rt<.51f);
    assert(SDL_DetachVirtualJoystick(id));assert(!sample().connected); SDL_CloseGamepad(g);SDL_Quit();puts("Nitro SDL virtual gamepad: passed 12 button mappings, release, triggers, sticks, disconnect");
}
