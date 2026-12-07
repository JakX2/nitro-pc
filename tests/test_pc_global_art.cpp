// Standalone archive regression; supply owner-local retail files, never commit them.
// clang++ -std=c++17 -O1 -g -fsanitize=address,undefined -I runtime -I <wiikit>/runtime tests/test_pc_global_art.cpp -o test_pc_global_art
// ./test_pc_global_art GLOBALB.BUN WiiText.bin [M03b_Controls.const]
#include "nitro_pc_global.h"
#include <cassert>
#include <fstream>
#include <iostream>
#include <iterator>

static std::vector<uint8_t> load(const char* path) {
    std::ifstream f(path,std::ios::binary);
    return {std::istreambuf_iterator<char>(f),{}};
}
int main(int argc,char** argv) {
    assert(argc==3||argc==4);
    using namespace nitro_pc_global;
    const auto original=load(argv[1]);
    const auto wii_text=load(argv[2]);
    if(argc==4) {
        const auto controls=load(argv[3]);
        assert(prepare_controls("controls",controls));
        assert(controls_overlay.bytes.size()==controls.size());
        for(size_t i=0;i<controls.size();++i)
            if(i!=0x30f)assert(controls_overlay.bytes[i]==controls[i]);
        assert(controls_overlay.bytes[0x30f]==0x40);
    }
    assert(original.size()==archive_size&&fingerprint(original.data(),original.size())==archive_hash);
    for(const std::string profile:{"arrows","wasd","xbox","ps4"}) {
        const bool kb=profile=="arrows"||profile=="wasd";
        const std::string mode=kb?"keyboard":profile;
        auto modified=original;
        assert(apply(modified.data(),modified.size(),mode,profile=="wasd"));
        assert(modified!=original);
        std::vector<std::pair<size_t,size_t>> ranges;
        auto slot=[&](size_t p,size_t c,unsigned depth) {
            ranges.emplace_back(p,p+(depth==8?512:32));
            ranges.emplace_back(c,c+(depth==8?16384:512));
        };
        if(kb) {
            slot(0xe280,0xb7600,8);
            slot(0x25c000,0x263100,4); slot(0x25da00,0x27a680,4);
            slot(0x25a400,0x260700,4); slot(0x25c400,0x263c00,4);
            slot(0x259e00,0x25fe00,4);
            slot(0x25a600,0x260a00,4);
            if(keyboard_menu_separated())slot(0x25f000,0x27fc00,4);
        } else {
            slot(0x10680,0x1ad780,8);
            slot(0x25ea00,0x27f300,4); slot(0x25ec00,0x27f600,4);
            slot(0x25f200,0x27ff00,4); slot(0x25f400,0x280200,4);
            slot(0x25ee00,0x27f900,4); slot(0x25f000,0x27fc00,4);
        }
        slot(0x25dc00,0x27b400,4);
        auto expected=original;
        const auto icon=kb?nitro_pc_art::key_label("R"):nitro_pc_art::key_label(profile=="ps4"?"SHR":"VIEW");
        assert(kb?patch_keyboard_restart(expected.data(),expected.size(),icon):patch_restart(expected.data(),expected.size(),icon));
        if(kb) {
            assert(std::equal(expected.begin()+0x25a600,expected.begin()+0x25a620,modified.begin()+0x25a600));
            assert(std::equal(expected.begin()+0x260a00,expected.begin()+0x260c00,modified.begin()+0x260a00));
        }
        assert(std::equal(expected.begin()+0x25dc00,expected.begin()+0x25dc20,modified.begin()+0x25dc00));
        assert(std::equal(expected.begin()+0x27b400,expected.begin()+0x27b600,modified.begin()+0x27b400));
        for(size_t i=0;i<original.size();++i) {
            if(std::none_of(ranges.begin(),ranges.end(),[&](auto r){return i>=r.first&&i<r.second;}))
                assert(modified[i]==original[i]);
        }
        auto bad=original;bad[0]^=1;const auto before=bad;
        assert(!apply(bad.data(),bad.size(),mode,kb));assert(bad==before);
        nitro_pc_art::Overlay o{"global",modified};
        std::vector<uint8_t> reassembled(original.size());
        for(size_t i=0;i<reassembled.size();i+=4093)
            o.read("global",i,reassembled.data()+i,std::min(size_t(4093),reassembled.size()-i));
        assert(reassembled==modified);
        std::cout<<profile<<" archive overlay verified\n";
    }
    auto disabled=original;assert(!apply(disabled.data(),disabled.size(),"off",false));assert(disabled==original);
    assert(nitro_pc_art::prepare_glyphs("w",wii_text,"keyboard"));
    const auto old=nitro_pc_art::glyphs.bytes;
    assert(nitro_pc_art::encode(nitro_pc_art::glyphs.bytes,0x2d80,0x6580,navigation()));
    for(size_t i=0;i<old.size();++i)
        if(!(i>=0x2d80&&i<0x2f80)&&!(i>=0x6580&&i<0x6b80))assert(old[i]==nitro_pc_art::glyphs.bytes[i]);
    std::cout<<"All four PC profiles, unchanged ranges, partial reads, fingerprint rejection, Wii fallback and navigation glyph passed\n";
}
