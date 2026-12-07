#include "nitro_pc_global.h"
#include <cassert>
#include <cstdio>

int main() {
    using namespace nitro_pc_art;
    CustomArt spec;
    assert(parse_custom("W|S|F|Left Shift|Q|R|Tab|1",spec));
    assert(spec.labels[0]=="W"&&spec.labels[2]=="F"&&spec.labels[3]=="LSH");
    assert(spec.labels[6]=="TAB"&&spec.navigation==1);
    assert(parse_custom("Up|Down|E|X|Q|R|Tab|2",spec)&&spec.navigation==2);
    assert(parse_custom("W|S|E|X|Q|R|Tab|3",spec)&&spec.navigation==3);
    assert(parse_custom("Up|Down|-|Mouse Middle|-|-|Keypad Enter|0",spec));
    assert(spec.labels[0]=="^"&&spec.labels[1]=="v"&&spec.labels[2]=="-");
    assert(spec.labels[3]=="M3"&&spec.labels[6]=="KENT"&&!spec.navigation);
    for(const char* bad:std::array<const char*,7>{nullptr,"","W|S|F|X|Q|R|Tab","W|S|F|X|Q|R|Tab|4","W|S|F|X|Q|R|Tab|1|0","W|S|F|Escape|Q|R|Tab|1","-|S|F|X|Q|R|Tab|1"})
        assert(!parse_custom(bad,spec));
    std::vector<std::string> keys={"Up","Down","Left","Right","Return","Keypad Enter","Backspace","Space","Tab","Left Shift","Right Shift","Left Ctrl","Right Ctrl","Left Alt","Right Alt","Insert","Delete","Home","End","PageUp","PageDown","Mouse Left","Mouse Right","Mouse Middle","Mouse X1","Mouse X2","-"};
    for(char c='A';c<='Z';++c)keys.emplace_back(1,c);
    for(char c='0';c<='9';++c){keys.emplace_back(1,c);keys.push_back(std::string("Keypad ")+c);}
    std::vector<uint64_t> hashes, global_hashes;
    for(const auto& name:keys) {
        const auto label=compact_key(name);
        assert(!label.empty());
        const auto canvas=key_label(label);
        unsigned dark=0,opaque=0;
        for(auto p:canvas.p){dark+=p.alpha&&p.gray==20;opaque+=p.alpha!=0;}
        assert(dark>0&&opaque>dark&&opaque<canvas.p.size());
        std::vector<uint8_t> bytes(4096,0xa5);
        assert(encode(bytes,16,1024,canvas));
        for(size_t i=0;i<bytes.size();++i)
            if(!(i>=16&&i<528)&&!(i>=1024&&i<2560))assert(bytes[i]==0xa5);
        const auto digest=hash(bytes);
        assert(std::find(hashes.begin(),hashes.end(),digest)==hashes.end());
        hashes.push_back(digest);
        // Actual GLOBALB CI4 encoder: verify exact write bounds and decoded indices.
        std::fill(bytes.begin(),bytes.end(),0xa5);
        assert(nitro_pc_global::encode(bytes.data(),bytes.size(),16,1024,canvas,4));
        for(size_t i=0;i<bytes.size();++i)
            if(!(i>=16&&i<48)&&!(i>=1024&&i<1536))assert(bytes[i]==0xa5);
        size_t pos=1024;
        for(int y=0;y<32;y+=8)for(int x=0;x<32;x+=8)
            for(int j=0;j<8;++j)for(int i=0;i<8;i+=2){
                unsigned a=bytes[pos]>>4,b=bytes[pos++]&15;
                const auto expected=[&](int xx) {
                    const auto p=canvas.p[size_t(y+j)*32+x+xx];
                    return p.alpha?1u+(unsigned(p.gray)*14+127)/255:0u;
                };
                assert(a==expected(i)&&b==expected(i+1));
            }
        const auto global_digest=hash(bytes);
        assert(std::find(global_hashes.begin(),global_hashes.end(),global_digest)==global_hashes.end());
        global_hashes.push_back(global_digest);
    }
    // The verified navigation slot receives different glyphs for each layout.
    std::vector<uint8_t> untouched(59776,0xa5),nav=untouched;
    assert(nitro_pc_global::patch_navigation(nav,0)&&nav==untouched);
    assert(!nitro_pc_global::patch_navigation(nav,4)&&nav==untouched);
    std::vector<uint64_t> nav_hashes;
    for(unsigned layout=1;layout<=3;++layout){
        nav=untouched;
        assert(nitro_pc_global::patch_navigation(nav,layout));
        auto expected=untouched;
        const auto canvas=nitro_pc_global::navigation(layout);
        assert(encode(expected,0x2d80,0x6580,canvas)&&nav==expected);
        for(size_t i=0;i<nav.size();++i)
            if(!(i>=0x2d80&&i<0x2f80)&&!(i>=0x6580&&i<0x6b80))assert(nav[i]==0xa5);
        auto digest=hash(nav);
        assert(std::find(nav_hashes.begin(),nav_hashes.end(),digest)==nav_hashes.end());
        nav_hashes.push_back(digest);
        // Verify each 10x10 key has a visible label.
        for(int x:{6,16,26}){
            unsigned dark=0;
            for(int y=16;y<26;++y)for(int xx=x-5;xx<x+5;++xx)
                dark+=canvas.p[size_t(y)*32+xx].gray==20&&canvas.p[size_t(y)*32+xx].alpha;
            assert(dark>0);
        }
        unsigned up_dark=0;
        for(int y=4;y<14;++y)for(int x=11;x<21;++x)
            up_dark+=canvas.p[size_t(y)*32+x].gray==20&&canvas.p[size_t(y)*32+x].alpha;
        assert(up_dark>0);
    }
    std::printf("Custom artwork: %zu distinct keycaps, both texture encoders, serialization and boundaries passed\n",keys.size());
}
