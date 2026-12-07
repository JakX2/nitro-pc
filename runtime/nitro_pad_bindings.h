#pragma once
#include <array>
#include <cstdlib>
#include <string>

namespace nitro_pad_bindings {
// Physical SDL positions, not vendor-specific button labels.
enum Input { South, East, West, North, Start, Back, LT, RT, LB, RB, Count };
enum Action { None, Pickup, Nitro, Look, Pause, Minus, Brake, Gas, ActionCount };
struct Map {
    std::array<Action,Count> actions{Pickup,Nitro,Nitro,Look,Pause,Minus,Brake,Gas,Brake,Gas};
    bool right_stick = false;
};
inline bool parse(const char* raw, Map& result) {
    if(!raw) return false;
    const std::string s(raw);
    if(s.size()!=Count+2||s[Count]!='|'||(s[Count+1]!='L'&&s[Count+1]!='R'))return false;
    Map m;
    std::array<bool,ActionCount> seen{};
    for(int i=0;i<Count;++i) {
        const char c=s[i];
        if(c<'0'||c>='0'+ActionCount)return false;
        m.actions[i]=static_cast<Action>(c-'0'); seen[m.actions[i]]=true;
    }
    for(int a:{Pickup,Nitro,Look,Pause,Brake,Gas})if(!seen[a])return false;
    m.right_stick=s[Count+1]=='R';
    result=m; return true;
}
inline const Map& active() {
    static const Map m=[] { Map out; parse(std::getenv("NITRO_PC_PAD_MAP"),out); return out; }();
    return m;
}
// Player slots are Wii guest channels, not persistent USB device identities.
inline const Map& for_channel(int chan) {
    static const std::array<Map,4> maps=[] {
        std::array<Map,4> out;
        const char* names[]={"NITRO_PC_PAD_MAP_P1","NITRO_PC_PAD_MAP_P2",
                             "NITRO_PC_PAD_MAP_P3","NITRO_PC_PAD_MAP_P4"};
        for(unsigned i=0;i<out.size();++i) {
            out[i]=active();
            parse(std::getenv(names[i]),out[i]);
        }
        return out;
    }();
    return chan>=0&&chan<4?maps[unsigned(chan)]:active();
}
// Prefer analog pedals for gas/brake; otherwise choose first assigned position.
inline int primary(const Map& m,Action action) {
    if(action==Gas||action==Brake)
        for(int i:{LT,RT})if(m.actions[i]==action)return i;
    for(int i=0;i<Count;++i)if(m.actions[i]==action)return i;
    return -1;
}
}
