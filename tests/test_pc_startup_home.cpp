// Standalone test; use pinned WiiKit runtime headers and assertions enabled.
#include "nitro_pc_home.h"
#include "nitro_pc_startup.h"
#include <cassert>
#include <cstdio>

int main() {
    unsigned n=0;
    for (bool skip : {false,true}) {
        for (unsigned s=0;s<8;++s) {
            assert(nitro_pc_startup::state(s,skip)==(skip&&(s==1||s==2)?3u:s)); ++n;
        }
        for (unsigned a=0;a<256;++a) {
            assert(nitro_pc_startup::warning_alpha(a,skip)==(skip?0:a)); ++n;
        }
        for (bool ready : {false,true}) {
            assert(nitro_pc_startup::frontend_timeout(15.0,skip,ready)==(skip&&ready?1.0:15.0)); ++n;
        }
    }
    for (bool allow : {false,true}) {
        for (unsigned bits=0;bits<65536;++bits) {
            PadState remote; remote.buttons=bits; remote.shake=true; remote.x=.7f;
            ClassicState pad[4];
            for (auto& p:pad) {p.buttons=bits;p.connected=true;p.lx=.5f;p.rt=.7f;}
            nitro_pc_home::filter(remote,pad,allow);
            assert(remote.buttons==(allow?bits:(bits&~0x8000u)) && remote.shake && remote.x==.7f);
            for (auto& p:pad)
                assert(p.buttons==(allow?bits:(bits&~0x800u)) && p.connected && p.lx==.5f && p.rt==.7f);
            ++n;
        }
    }
    std::printf("Passed %u startup/input decision cases\n",n);
}
