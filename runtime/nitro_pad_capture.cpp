// Standalone SDL3 input capture. No guest code, original assets or saves.
#include "nitro_pad_capture.h"
#include <cstdio>
#include <map>
#include <cstring>

struct Device { SDL_Gamepad* pad; nitro_pad_capture::Gate gate; };
int main(int argc,char** argv) {
    const bool detect=argc==2&&!std::strcmp(argv[1],"--detect");
    if(argc!=1&&!detect)return 4;
    SDL_SetHint(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS,"1");
    if(!SDL_Init(SDL_INIT_GAMEPAD)){
        std::fprintf(stderr,"SDL gamepad initialization: %s\n",SDL_GetError());return 2;
    }
    if(detect) {
        // Allow SDL's initial device enumeration to settle, without waiting for input.
        const auto until=SDL_GetTicks()+300;
        do { SDL_PumpEvents();SDL_UpdateGamepads();SDL_Delay(20); } while(SDL_GetTicks()<until);
        int count=0;auto* ids=SDL_GetGamepads(&count);
        if(!ids&&count!=0){SDL_Quit();return 2;}
        nitro_pad_capture::Detection found;
        for(int i=0;ids&&i<count;++i) {
            if(auto* g=SDL_OpenGamepad(ids[i])) {
                found.add(SDL_GetGamepadType(g));SDL_CloseGamepad(g);
            } else {
                // A failed device open must not be reported as "no controller".
                found.add(SDL_GAMEPAD_TYPE_UNKNOWN);
            }
        }
        SDL_free(ids);
        std::printf("%s|%u\n",found.scheme(),found.count);
        SDL_Quit();return 0;
    }
    std::map<SDL_JoystickID,Device> devices;
    const auto deadline=SDL_GetTicks()+12000;
    int status=3;
    while(SDL_GetTicks()<deadline) {
        SDL_PumpEvents();
        SDL_UpdateGamepads();
        for(auto i=devices.begin();i!=devices.end();) {
            if(!SDL_GamepadConnected(i->second.pad)) {
                SDL_CloseGamepad(i->second.pad);i=devices.erase(i);
            } else ++i;
        }
        int count=0;auto* ids=SDL_GetGamepads(&count);
        for(int i=0;ids&&i<count;++i) {
            if(!devices.count(ids[i]))if(auto* pad=SDL_OpenGamepad(ids[i]))
                devices.emplace(ids[i],Device{pad,{}});
        }
        SDL_free(ids);
        int hit=-1, hits=0;const char* brand="unknown";
        for(auto& item:devices) {
            const int v=item.second.gate.sample(nitro_pad_capture::read(item.second.pad));
            if(v>=0){hit=v;++hits;brand=nitro_pad_capture::artwork(SDL_GetGamepadType(item.second.pad));}
        }
        if(hits==1){std::printf("%d|%s\n",hit,brand);status=0;break;}
        if(hits>1)for(auto& item:devices)item.second.gate.neutral=0;
        SDL_Delay(20);
    }
    for(auto& item:devices)SDL_CloseGamepad(item.second.pad);
    SDL_Quit();
    return status;
}
