#pragma once
#include "nitro_pc_art.h"
#include "rt.h"

namespace nitro_pc_global {
using nitro_pc_art::Canvas;
constexpr size_t archive_size = 3411740;
constexpr uint64_t archive_hash = UINT64_C(0xcc7b20a76233cca1);
inline nitro_pc_art::Overlay disc_overlay, controls_overlay;
// The original Controls APT constants reuse CROSS for accelerate. In
// keyboard mode point that constant at CLASSIC_R instead. Its existing
// string is in the very same table, so no file sizes or offsets move.
inline bool redirect_controls_gas(std::vector<uint8_t>& b) {
    constexpr size_t entry=0x30c, cross=0xacc, classic_r=0xa40;
    const uint8_t expected[]={0,0,0x0a,0xcc};
    if(b.size()!=3874||std::memcmp(b.data()+entry,expected,4)||
       std::memcmp(b.data()+cross,"CROSS",6)||
       std::memcmp(b.data()+classic_r,"CLASSIC_R",10))return false;
    b[entry+2]=0x0a;b[entry+3]=0x40;
    return true;
}
inline bool prepare_controls(std::string path,std::vector<uint8_t> b) {
    controls_overlay={};
    if(b.size()!=3874||nitro_pc_art::hash(b)!=UINT64_C(0x3ec8ba45cf25af5b)||
       !redirect_controls_gas(b))return false;
    controls_overlay={std::move(path),std::move(b)};
    return true;
}
inline bool keyboard_menu_separated(){return !controls_overlay.bytes.empty();}

// The GLOBALB textures have a single RGB5A3 TLUT, unlike the paired
// color/alpha textures in the APT library. Index zero is transparent.
inline bool encode(uint8_t* data, size_t size, size_t pal, size_t color,
                   const Canvas& c, unsigned depth) {
    if (!data || c.w <= 0 || c.h <= 0 || c.w % 8 || c.h % 8 ||
        (depth != 4 && depth != 8)) return false;
    const size_t n = size_t(c.w) * size_t(c.h) * depth / 8;
    if (pal > size || size-pal < 512 || color > size || size-color < n) return false;
    const unsigned levels = (1u << depth) - 1;
    data[pal] = data[pal+1] = 0;
    for (unsigned i=1; i<=levels; ++i) {
        const unsigned gray = ((i-1)*31 + (levels-1)/2)/(levels-1);
        const unsigned rgb = 0x8000u | (gray<<10) | (gray<<5) | gray;
        data[pal+2*i] = uint8_t(rgb>>8); data[pal+2*i+1] = uint8_t(rgb);
    }
    auto index = [&](int x,int y) {
        const auto p=c.p[size_t(y)*c.w+x];
        return p.alpha ? 1u+(unsigned(p.gray)*(levels-1)+127)/255 : 0u;
    };
    size_t pos=color;
    const int th=depth==8?4:8;
    for(int y=0;y<c.h;y+=th) for(int x=0;x<c.w;x+=8)
        for(int j=0;j<th;++j) for(int i=0;i<8;i+=depth==8?1:2) {
            unsigned v=index(x+i,y+j);
            if(depth==4) v=(v<<4)|index(x+i+1,y+j);
            data[pos++]=uint8_t(v);
        }
    return true;
}
inline void text(Canvas& c,char ch,int x,int y,int s,uint8_t gray) {
    const char* rows=nullptr;
    switch(ch) {
    case 'W': rows="10001100011000110101101011010101010"; break;
    case 'Q': rows="01110100011000110001101011001001101"; break;
    case 'L': rows="10000100001000010000100001000011111"; break;
    case 'I': rows="11111001000010000100001000010011111"; break;
    case 'J': rows="00111000100001000010000101001001100"; break;
    case 'K': rows="10001100101010011000101001001010001"; break;
    case '2': rows="01110100010000100010001000100011111"; break;
    default: c.letter(ch,x,y,s,gray); return;
    }
    for(int j=0;j<7;++j) for(int i=0;i<5;++i)
        if(rows[j*5+i]=='1') c.rect(x-5*s/2+i*s,y-7*s/2+j*s,s,s,0,gray);
}
inline Canvas key(char ch) {
    Canvas c(32,32); c.rect(2,5,28,22,4,240);
    if(ch=='^'||ch=='v') {
        int a=ch=='^'?10:22,b=ch=='^'?22:10,m=16;
        c.line(16,a,16,b,3,20); c.line(16,a,10,m,3,20); c.line(16,a,22,m,3,20);
    } else text(c,ch,16,16,3,20);
    return c;
}
inline Canvas trigger(char side,bool ps) {
    Canvas c(32,32); c.rect(1,6,30,20,5,240);
    text(c,side,9,16,2,20); text(c,ps?'2':'T',22,16,2,20); return c;
}
inline Canvas navigation(unsigned layout=1) {
    Canvas c(32,32);
    const char* keys=layout==2?"WASD":"IJKL";
    const int xs[4]={16,6,16,26},ys[4]={9,21,21,21};
    const int dx[4]={0,-1,0,1},dy[4]={-1,0,1,0};
    for(unsigned i=0;i<4;++i){
        const int x=xs[i],y=ys[i];
        c.rect(x-5,y-5,10,10,1,240);
        if(layout==3) {
            const int ax=x+3*dx[i],ay=y+3*dy[i];
            c.line(ax,ay,x-3*dx[i],y-3*dy[i],1,20);
            c.line(ax,ay,x+3*dy[i],y-3*dx[i],1,20);
            c.line(ax,ay,x-3*dy[i],y+3*dx[i],1,20);
        } else text(c,keys[i],x,y,1,20);
    }
    return c;
}
// Same verified WiiText DPAD slot for every supported navigation layout.
inline bool patch_navigation(std::vector<uint8_t>& bytes,unsigned layout) {
    if(layout==0)return true;
    if(layout>3)return false;
    return nitro_pc_art::encode(bytes,0x2d80,0x6580,navigation(layout));
}
// The race-results FEng screen uses GLOBALB, not only the APT WiiText
// library. Verified retail CLASSIC_MINUS CI4 slot (original circled "-").
inline bool patch_restart(uint8_t* data,size_t size,const Canvas& icon) {
    return encode(data,size,0x25dc00,0x27b400,icon,4);
}
// Remote/Nunchuk R2 is a separate, byte-identical retail minus image.
// CLASSIC_MINUS alone does not affect the keyboard's results footer.
inline bool patch_keyboard_restart(uint8_t* data,size_t size,const Canvas& icon) {
    return patch_restart(data,size,icon)&&encode(data,size,0x25a600,0x260a00,icon,4);
}
inline bool patch_keyboard_accept(uint8_t* data,size_t size,const Canvas& gas,bool separate) {
    // When the verified Controls constant is available, show Enter in
    // menus and the actual gas binding on the Controls page. Otherwise
    // preserve the old accelerator glyph rather than show false guidance.
    if(!separate)return encode(data,size,0x25c000,0x263100,gas,4);
    return encode(data,size,0x25f000,0x27fc00,gas,4)&&
           encode(data,size,0x25c000,0x263100,nitro_pc_art::glyph('e',true),4);
}
inline uint64_t fingerprint(const uint8_t* data,size_t n) {
    uint64_t h=UINT64_C(14695981039346656037);
    for(size_t i=0;i<n;++i) h=(h^data[i])*UINT64_C(1099511628211);
    return h;
}
inline bool apply(uint8_t* data,size_t size,const std::string& mode,bool wasd,bool separate=keyboard_menu_separated()) {
    if((mode!="keyboard"&&mode!="custom"&&mode!="xbox"&&mode!="ps4")||!data||size!=archive_size||
       fingerprint(data,size)!=archive_hash) return false;
    auto put=[&](size_t p,size_t c,const Canvas& a,unsigned depth=4){return encode(data,size,p,c,a,depth);};
    if(mode=="custom") {
        nitro_pc_art::CustomArt custom;
        if(!nitro_pc_art::custom_art(custom))return false;
        return put(0xe280,0xb7600,nitro_pc_art::keyboard(),8)&&
            patch_keyboard_accept(data,size,nitro_pc_art::key_label(custom.labels[0]),separate)&&
            put(0x25da00,0x27a680,nitro_pc_art::key_label(custom.labels[1]))&&
            put(0x25a400,0x260700,nitro_pc_art::key_label(custom.labels[2]))&&
            put(0x25c400,0x263c00,nitro_pc_art::key_label(custom.labels[3]))&&
            put(0x259e00,0x25fe00,nitro_pc_art::key_label(custom.labels[4]))&&
            patch_keyboard_restart(data,size,nitro_pc_art::key_label(custom.labels[5]));
    }
    if(mode=="keyboard") {
        // CTRL_NUNCHUK and the exact glyphs referenced by M03b_Controls.
        return put(0xe280,0xb7600,nitro_pc_art::keyboard(),8)&&
            patch_keyboard_accept(data,size,key(wasd?'W':'^'),separate)&&
            put(0x25da00,0x27a680,key(wasd?'S':'v'))&& // TRIANGLE = Remote B
            put(0x25a400,0x260700,key('E'))&& // R1 = Nunchuk Z
            put(0x25c400,0x263c00,key('X'))&& // SHAKE
            put(0x259e00,0x25fe00,key('Q'))&& // L1 = Nunchuk C
            patch_keyboard_restart(data,size,nitro_pc_art::key_label("R"));
    }
    const bool ps=mode=="ps4";
    if(nitro_pc_art::custom_pad()) {
        using namespace nitro_pad_bindings;
        return put(0x10680,0x1ad780,nitro_pc_art::pad_controller(ps),8)&&
            put(0x25ea00,0x27f300,nitro_pc_art::pad_action(Pickup,ps))&&
            put(0x25ec00,0x27f600,nitro_pc_art::pad_action(Nitro,ps))&&
            put(0x25f400,0x280200,nitro_pc_art::pad_action(Look,ps))&&
            put(0x25ee00,0x27f900,nitro_pc_art::pad_action(Brake,ps))&&
            put(0x25f000,0x27fc00,nitro_pc_art::pad_action(Gas,ps))&&
            patch_restart(data,size,nitro_pc_art::pad_action(Minus,ps));
    }
    return put(0x10680,0x1ad780,nitro_pc_art::controller(ps),8)&&
        put(0x25ea00,0x27f300,nitro_pc_art::glyph(ps?'x':'A',false))&&
        put(0x25ec00,0x27f600,nitro_pc_art::glyph(ps?'o':'B',false))&&
        put(0x25f200,0x27ff00,nitro_pc_art::glyph(ps?'s':'X',false))&&
        put(0x25f400,0x280200,nitro_pc_art::glyph(ps?'t':'Y',false))&&
        put(0x25ee00,0x27f900,trigger('L',ps))&&
        put(0x25f000,0x27fc00,trigger('R',ps))&&
        patch_restart(data,size,nitro_pc_art::pad_action(nitro_pad_bindings::Minus,ps,nitro_pad_bindings::Map{}));
}
inline bool wasd_profile() {
    const char* p=std::getenv("NITRO_PC_PROMPTS"); return p&&!std::strcmp(p,"wasd");
}
inline bool prepare_disc(std::string path,std::vector<uint8_t> data,const std::string& mode) {
    disc_overlay={};
    if(!apply(data.data(),data.size(),mode,wasd_profile()))return false;
    disc_overlay={std::move(path),std::move(data)}; return true;
}
// Called only after original JLZ decompression has returned its output size.
// Never alter the compressed source or a guest buffer outside mapped RAM.
inline void patch_guest(uint32_t destination,uint32_t size) {
    if(size!=archive_size)return;
    const auto mode=nitro_pc_art::mode(); if(mode.empty())return;
    uint32_t a=destination;
    if(a>=0xc0000000u&&a<0xe0000000u)a-=0x40000000u;
    const uint64_t end=uint64_t(a)+size;
    if(!((a>=0x80000000u&&end<=0x81800000u)||(a>=0x90000000u&&end<=0x94000000u)))return;
    if(apply(host(a),size,mode,wasd_profile()))
        rt_log("nitro input: GLOBALB controls artwork (%s, JDLZ)",mode.c_str());
}
}
