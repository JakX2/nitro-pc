// Compile and exercise the real transformed WPAD implementation using guest
// memory, hook and video-state stubs. No original game data needed.
#include "rt.h"
#include "video.h"
#include <cassert>
#include <array>
#include <vector>
#include <string>
#include <map>

static std::array<uint8_t,4096> memory{};
uint8_t* g_mem=memory.data();
static PadState remote;
static ClassicState pads[4];
static uint64_t ticks=0;
static std::map<std::string,PPCFunc> hooks;
struct Event {uint32_t cb,chan,value;};
static std::vector<Event> events;
void rt_log(const char*,...) {}
uint64_t os_tb_now(){return ticks;}
void ppc_call_indirect(PPCContext& c,uint32_t addr){events.push_back({addr,c.r[3],c.r[4]});}
static void noop(PPCContext&) {}
PPCFunc ppc_hook(const char* name,PPCFunc f){hooks[name]=f;return noop;}
PadState video_pad(){return remote;}
ClassicState video_classic(int chan){return pads[chan];}
void video_set_rumble(int,bool){}
uint32_t ppc_io_read(uint32_t,int){assert(false);return 0;}
void ppc_io_write(uint32_t,uint32_t,int){assert(false);}
void nitro_wpad_set_mixed(bool);

static uint32_t invoke(const char* name,uint32_t chan,uint32_t a=0,uint32_t b=0){
    PPCContext c{};c.r[3]=chan;c.r[4]=a;c.r[5]=b;hooks.at(name)(c);return c.r[3];
}
int main(){
    wpad_install();wpad_set_kpad_status_size(0xb0);
    pads[0].connected=true;pads[1].connected=true;pads[2].connected=true;
    remote.buttons=0x0800;remote.sx=.5f;remote.sy=-.5f;
    pads[1].buttons=0x200; pads[1].lx=-.75f; pads[1].rt=1;
    pads[2].buttons=0x40; pads[2].ly=.5f;
    constexpr uint32_t sample=128;
    wpad_set_nunchuk(true);
    assert(invoke("WPADProbe",0,sample)==0&&ld32(sample)==1);
    assert(invoke("WPADProbe",1,sample)==uint32_t(-1)&&ld32(sample)==253);
    nitro_wpad_set_mixed(true);
    for(unsigned chan=0;chan<4;++chan){
        invoke("WPADSetConnectCallback",chan,100+chan);
        invoke("WPADSetExtensionCallback",chan,200+chan);
    }
    ticks=20000000;
    assert(invoke("WPADProbe",1,sample)==0&&ld32(sample)==2);
    assert(events.size()==6);
    assert(events[1].cb==200&&events[1].value==1);
    assert(events[3].cb==201&&events[3].value==2);
    assert(events[5].cb==202&&events[5].value==2);
    assert(invoke("WPADProbe",3,sample)==uint32_t(-1)&&ld32(sample)==253);
    memory.fill(0xa5);
    assert(invoke("KPADRead",0,sample,1)==1);
    assert(ld8(sample+0x5c)==1&&ld8(sample+0x5f)==5&&ld32(sample)==0x800);
    assert(as_f32(ld32(sample+0x60))==.5f&&as_f32(ld32(sample+0x64))==-.5f);
    assert(ld8(sample+0xb0)==0xa5);
    assert(invoke("KPADRead",1,sample,1)==1);
    assert(ld8(sample+0x5c)==2&&ld8(sample+0x5f)==8&&ld32(sample)==0);
    assert(ld32(sample+0x60)==0x200&&ld32(sample+0x64)==0x200);
    assert(as_f32(ld32(sample+0x6c))==-.75f&&as_f32(ld32(sample+0x80))==1);
    assert(invoke("KPADRead",2,sample,1)==1&&ld32(sample+0x60)==0x40);
    pads[1].buttons=0;
    assert(invoke("KPADRead",1,sample,1)==1&&ld32(sample+0x68)==0x200);
    assert(invoke("KPADRead",2,sample,1)==1&&ld32(sample+0x60)==0x40&&ld32(sample+0x64)==0);
    memory.fill(0xa5);
    invoke("WPADRead",0,sample);assert(ld8(sample+0x28)==1&&ld8(sample+0x32)==0xa5);
    invoke("WPADRead",1,sample);assert(ld8(sample+0x28)==2&&ld8(sample+0x36)==0xa5);
    assert(invoke("WPADGetDataFormat",0)==5&&invoke("WPADGetDataFormat",1)==8);
    // Same button held on a replacement pad must produce a fresh edge,
    // not inherit the previous device's held mask.
    pads[1].buttons=0x40;
    assert(invoke("KPADRead",1,sample,1)==1&&ld32(sample+0x64)==0x40);
    pads[1].connected=false;
    assert(invoke("WPADProbe",1,sample)==uint32_t(-1));
    assert(events.back().cb==101&&events.back().value==uint32_t(-1));
    pads[1].connected=true;
    assert(invoke("WPADProbe",1,sample)==0&&events.back().cb==201);
    assert(invoke("KPADRead",1,sample,1)==1&&ld32(sample+0x64)==0x40);
    // Other channels retain their own button history.
    assert(invoke("KPADRead",2,sample,1)==1&&ld32(sample+0x64)==0);
    // Also cover polling without a registered connection callback.
    invoke("WPADSetConnectCallback",1,0);
    pads[1].connected=false;
    assert(invoke("KPADRead",1,sample,1)==0);
    pads[1].connected=true;
    assert(invoke("KPADRead",1,sample,1)==1&&ld32(sample+0x64)==0x40);
    nitro_wpad_set_mixed(false);wpad_set_classic(true);
    assert(invoke("WPADProbe",0,sample)==0&&ld32(sample)==2);
    wpad_set_classic(false);
    assert(invoke("WPADProbe",1,sample)==uint32_t(-1));
}
