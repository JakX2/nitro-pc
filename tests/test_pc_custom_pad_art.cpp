#include "nitro_pc_art.h"
#include <cassert>
#include <cstdio>

int main() {
    using namespace nitro_pc_art;
    using namespace nitro_pad_bindings;
    assert(custom_pad());
    assert(active().right_stick);
    auto digest=[](const Canvas& c) {
        std::vector<uint8_t> b(4096,0xa5);
        assert(encode(b,16,1024,c));
        return hash(b);
    };
    assert(digest(pad_action(Pickup,false))==digest(glyph('B',false)));
    assert(digest(pad_action(Nitro,false))==digest(glyph('A',false)));
    assert(digest(pad_action(Pickup,true))==digest(glyph('o',false)));
    assert(digest(pad_action(Nitro,true))==digest(glyph('x',false)));
    assert(digest(pad_action(Gas,false))==digest(key_label("LT")));
    assert(digest(pad_action(Brake,false))==digest(key_label("RT")));
    assert(digest(pad_action(Gas,true))==digest(key_label("L2")));
    assert(digest(pad_action(Brake,true))==digest(key_label("R2")));
    // Real shared texture-slot helper: check byte-for-byte output and guards
    // on synthetic storage with identical layout, not a fabricated retail hash.
    Map custom;
    assert(parse("2123547667|R",custom)); // Start=Minus, Back=Pause
    for(bool ps:{false,true}) {
        for(bool customized:{false,true}) {
            const Map map=customized?custom:Map{};
            std::vector<uint8_t> b(59776,0xa5),expected=b;
            assert(patch_pad_glyphs(b,ps,map,customized));
            const struct {size_t p,c; Action a;} slots[]={
                {0x3380,0x7780,Pickup},{0x4b80,0xd180,Nitro},{0x3580,0x7d80,Look},
                {0x2780,0x5380,Minus},{0x4180,0xa180,Pause}
            };
            for(auto slot:slots)assert(encode(expected,slot.p,slot.c,pad_action(slot.a,ps,map)));
            if(!customized)assert(encode(expected,0x4580,0xbf80,glyph(ps?'s':'X',false)));
            assert(b==expected);
            assert(digest(pad_action(Pause,ps,map))==digest(key_label(customized?(ps?"SHR":"VIEW"):(ps?"OPT":"MENU"))));
            assert(digest(pad_action(Minus,ps,map))==digest(key_label(customized?(ps?"OPT":"MENU"):(ps?"SHR":"VIEW"))));
        }
        const auto plain=controller(ps),left=controller(ps,1),right=pad_controller(ps);
        auto pixels=[](const Canvas& c) {
            std::vector<uint8_t> b; for(auto p:c.p){b.push_back(p.gray);b.push_back(p.alpha);} return b;
        };
        assert(pixels(plain)!=pixels(left)&&pixels(plain)!=pixels(right)&&pixels(left)!=pixels(right));
        const auto check=[&](const Canvas& c,int cx,int cy){
            for(int y=0;y<128;++y)for(int x=0;x<128;++x){
                const auto p=plain.p[size_t(y)*128+x],q=c.p[size_t(y)*128+x];
                if(p.alpha!=q.alpha||p.gray!=q.gray)assert(std::abs(x-cx)<=14&&std::abs(y-cy)<=14);
            }
        };
        check(left,ps?47:34,ps?76:49);check(right,81,76);
    }
    Map unbound;
    assert(parse("1223406767|L",unbound));
    assert(digest(pad_action(Minus,false,unbound))==digest(key_label("-")));
    std::puts("Custom gamepad artwork: mapped action slots, pause/minus, bounds and steering selection passed");
}
