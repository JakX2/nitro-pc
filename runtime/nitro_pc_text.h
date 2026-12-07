#pragma once
// Private, fixed-size English localization overlay for PC input profiles.
// Original assets are never written. Only the exact retail table is accepted.
#include "rt.h"
#include "nitro_pad_bindings.h"
#include <algorithm>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

namespace nitro_pc_text {
inline std::string source_path;
inline std::vector<uint8_t> bytes;
inline uint32_t le32(const uint8_t* p) {
    return uint32_t(p[0]) | uint32_t(p[1]) << 8 | uint32_t(p[2]) << 16 | uint32_t(p[3]) << 24;
}
inline bool change(std::vector<uint8_t>& data, uint32_t key, const char* text) {
    constexpr size_t table = 0x24, base = 0x2bf4, count = 1402;
    for (size_t i = 0; i < count; ++i) {
        const auto* entry = data.data() + table + i*8;
        if (le32(entry) != key) continue;
        size_t pos = base + le32(entry+4);
        if (pos >= data.size()) return false;
        auto first = data.begin()+pos;
        auto end = std::find(first,data.end(),uint8_t(0));
        size_t n = std::strlen(text);
        if (end == data.end() || n > size_t(end-first)) return false;
        std::fill(first,end,uint8_t(0));
        std::memcpy(data.data()+pos,text,n);
        return true;
    }
    return false;
}
// Verified English retail title key, originally "Press the A Button to continue".
constexpr uint32_t title_key=0x5dd496d8;
inline std::string pad_title(bool ps,const nitro_pad_bindings::Map& map) {
    using namespace nitro_pad_bindings;
    const char* xbox[]={"A","B","X","Y","Menu","View","LT","RT","LB","RB"};
    const char* playstation[]={"X","Circle","Square","Triangle","Options","Share","L2","R2","L1","R1"};
    const int i=primary(map,Pickup);
    return i>=0&&i<Count ? std::string("Press ")+(ps?playstation[i]:xbox[i])+" to continue" : "";
}
inline bool patch_title(std::vector<uint8_t>& data,const char* profile,const nitro_pad_bindings::Map& map={}) {
    if(!profile||data.size()!=57560)return false;
    const std::string p(profile);
    if(p=="arrows"||p=="wasd"||p=="custom")return change(data,title_key,"Press Enter to continue");
    if(p!="xbox"&&p!="ps4")return false;
    const auto title=pad_title(p=="ps4",map);
    return !title.empty()&&change(data,title_key,title.c_str());
}
inline bool prepare(const std::string& path, std::vector<uint8_t> data, const char* profile,
                    const nitro_pad_bindings::Map& map={}) {
    bytes.clear(); source_path.clear();
    if (!profile || (std::strcmp(profile,"arrows") && std::strcmp(profile,"wasd") && std::strcmp(profile,"custom") &&
                     std::strcmp(profile,"xbox") && std::strcmp(profile,"ps4"))) return false;
    if (data.size() != 57560) return false;
    uint64_t hash = UINT64_C(14695981039346656037);
    for (auto v : data) hash = (hash ^ v) * UINT64_C(1099511628211);
    if (hash != UINT64_C(0x99b9754749fd1723) || le32(data.data()+8) != 1402 ||
        le32(data.data()+16)+8 != 0x2bf4) return false;
    if(!patch_title(data,profile,map))return false;
    if(!std::strcmp(profile,"xbox")||!std::strcmp(profile,"ps4")) {
        // Do not apply keyboard tutorial text to controllers.
        bytes=std::move(data);source_path=path;return true;
    }
    const bool wasd = std::strcmp(profile,"wasd")==0;
    const bool custom = std::strcmp(profile,"custom")==0;
    struct Edit { uint32_t key; const char* arrows; const char* wasd; };
    static const Edit edits[] = {
        {0x1149d4d7,"Keyboard","Keyboard"}, {0xbbb088b9,"Keyboard","Keyboard"},
        {0x3c76d8c8,"Steer: Left / Right","Steer: A / D"},
        {0x1c4d4ee5,"Nitro [Alt/X]","Nitro [Alt/X]"},
        {0x9daa94c4,"Hold Up to accelerate. Tap Down or Space while steering to drift.",
                    "Hold W to accelerate. Tap S or Space while steering to drift."},
        {0x6625afd7,"Press Alt or X for nitro.","Press Alt or X for nitro."},
        {0xd8af6485,"Gas [Up]","Gas [W]"},
        {0xc1c92f0f,"Brake [Down]","Brake [S]"},
        {0x890c1adc,"Pickup [E]","Pickup [E]"},
        {0xe7425450,"Back [Q]","Back [Q]"},
        {0xc2e3e20d,"Reset [R]","Reset [R]"}
    };
    // Do not display fixed key names in shared tutorial/action text for custom profiles.
    static const char* custom_text[]={
        "Keyboard","Keyboard","Steer: Keys","Nitro",
        "Accelerate and tap brake while steering to drift.",
        "Use your nitro key.",
        "Gas","Brake","Pickup","Back","Reset"
    };
    static_assert(sizeof(custom_text)/sizeof(custom_text[0])==sizeof(edits)/sizeof(edits[0]));
    for(size_t i=0;i<sizeof(edits)/sizeof(edits[0]);++i) {
        const auto& e=edits[i];
        if(!change(data,e.key,custom?custom_text[i]:wasd?e.wasd:e.arrows))return false;
    }
    bytes = std::move(data); source_path = path;
    return true;
}
inline void overlay(const std::string& path, uint64_t offset, uint8_t* out, size_t count) {
    if (bytes.empty() || path != source_path || offset >= bytes.size()) return;
    size_t n = std::min(count,bytes.size()-size_t(offset));
    std::memcpy(out,bytes.data()+size_t(offset),n);
}
}
