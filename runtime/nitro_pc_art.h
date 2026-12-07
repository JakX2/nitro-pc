#pragma once
// Original procedural PC artwork for the verified retail Nitro texture slots.
// No third-party artwork or original game data is distributed.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <utility>

namespace nitro_pc_art {
struct Pixel { uint8_t gray=0, alpha=0; };
struct Canvas {
    int w,h;
    std::vector<Pixel> p;
    Canvas(int width,int height):w(width),h(height),p(size_t(w)*h) {}
    void rect(int x,int y,int ww,int hh,int r,uint8_t gray) {
        for(int j=std::max(y,0);j<std::min(y+hh,h);++j)
            for(int i=std::max(x,0);i<std::min(x+ww,w);++i) {
                int dx=std::max({x+r-i, i-(x+ww-r-1),0});
                int dy=std::max({y+r-j, j-(y+hh-r-1),0});
                if(dx*dx+dy*dy<=r*r) p[size_t(j)*w+i]={gray,255};
            }
    }
    void ellipse(int cx,int cy,int rx,int ry,uint8_t gray) {
        for(int y=std::max(0,cy-ry);y<std::min(h,cy+ry+1);++y)
            for(int x=std::max(0,cx-rx);x<std::min(w,cx+rx+1);++x)
                if(double(x-cx)*(x-cx)/(rx*rx)+double(y-cy)*(y-cy)/(ry*ry)<=1.0)
                    p[size_t(y)*w+x]={gray,255};
    }
    void line(int x,int y,int xx,int yy,int thickness,uint8_t gray) {
        int n=std::max(std::abs(xx-x),std::abs(yy-y));
        for(int i=0;i<=n;++i) {
            int a=n?x+(xx-x)*i/n:x,b=n?y+(yy-y)*i/n:y;
            rect(a-thickness/2,b-thickness/2,thickness,thickness,0,gray);
        }
    }
    void letter(char c,int cx,int cy,int s,uint8_t gray) {
        const char* rows=nullptr;
        switch(c) {
        case 'A': rows="01110100011000111111100011000110001";break;
        case 'B': rows="11110100011000111110100011000111110";break;
        case 'X': rows="10001100010101000100010101000110001";break;
        case 'Y': rows="10001100010101000100001000010000100";break;
        case 'R': rows="11110100011000111110101001001010001";break;
        case 'T': rows="11111001000010000100001000010000100";break;
        case 'M': rows="10001110111010110101100011000110001";break;
        case 'S': rows="01111100001000001110000010000111110";break;
        case 'E': rows="11111100001000011110100001000011111";break;
        case 'N': rows="10001110011010110011100011000110001";break;
        case 'D': rows="11110100011000110001100011000111110";break;
        case 'O': rows="01110100011000110001100011000101110";break;
        default:return;
        }
        for(int j=0;j<7;++j)for(int i=0;i<5;++i)
            if(rows[j*5+i]=='1')rect(cx-5*s/2+i*s,cy-7*s/2+j*s,s,s,0,gray);
    }
    void symbol(char c,int x,int y,int r,uint8_t gray) {
        if(c=='+'){line(x-r,y,x+r,y,2,gray);line(x,y-r,x,y+r,2,gray);}
        else if(c=='-')line(x-r,y,x+r,y,2,gray);
        else if(c=='x'){line(x-r,y-r,x+r,y+r,2,gray);line(x+r,y-r,x-r,y+r,2,gray);}
        else if(c=='o'){ellipse(x,y,r,r,gray);ellipse(x,y,std::max(1,r-2),std::max(1,r-2),240);}
        else if(c=='s'){rect(x-r,y-r,2*r+1,2*r+1,0,gray);rect(x-r+2,y-r+2,2*r-3,2*r-3,0,240);}
        else if(c=='t'){line(x,y-r,x-r,y+r,2,gray);line(x-r,y+r,x+r,y+r,2,gray);line(x+r,y+r,x,y-r,2,gray);}
        else if(c=='e'){line(x+r,y-r,x+r,y+2,2,gray);line(x+r,y+2,x-r,y+2,2,gray);line(x-r,y+2,x-r+4,y-2,2,gray);line(x-r,y+2,x-r+4,y+6,2,gray);}
        else if(c=='b'){line(x+r,y,x-r,y,2,gray);line(x-r,y,x-r+5,y-5,2,gray);line(x-r,y,x-r+5,y+5,2,gray);}
        else letter(c,x,y,r>=8?3:r>=5?2:1,gray);
    }
};
inline Canvas controller(bool ps) {
    Canvas c(128,128);
    // White/gray, front-facing silhouette matching the original UI's art style.
    c.rect(23,37,82,52,17,175); c.ellipse(32,74,22,32,175);c.ellipse(96,74,22,32,175);
    c.rect(20,33,88,49,17,235);c.ellipse(32,70,20,30,235);c.ellipse(96,70,20,30,235);
    c.rect(26,29,25,9,4,125);c.rect(77,29,25,9,4,125);
    if(ps) {
        c.rect(47,37,34,27,4,155);c.rect(49,39,30,23,3,200);
        c.rect(41,42,4,10,2,95);c.rect(83,42,4,10,2,95);
    } else {
        c.ellipse(64,43,7,7,95);c.symbol('x',64,43,3,240);
        c.rect(51,55,7,5,2,95);c.rect(70,55,7,5,2,95);
    }
    auto stick=[&](int x,int y){c.ellipse(x,y,11,11,100);c.ellipse(x,y,8,8,50);c.ellipse(x,y,5,5,80);};
    stick(ps?47:34,ps?76:49);stick(81,76);
    int dx=ps?32:48,dy=ps?49:72;
    c.rect(dx-4,dy-12,9,25,2,85);c.rect(dx-12,dy-4,25,9,2,85);
    const int buttons[4][3]={{96,40,ps?'t':'Y'},{105,49,ps?'o':'B'},{96,58,ps?'x':'A'},{87,49,ps?'s':'X'}};
    for(const auto& b:buttons){
        c.ellipse(b[0],b[1],5,5,240);c.symbol(char(b[2]),b[0],b[1],3,35);
    }
    return c;
}
inline Canvas keyboard() {
    Canvas c(128,128);
    c.rect(6,43,94,46,5,175);c.rect(7,40,92,46,5,235);
    for(int row=0;row<4;++row)for(int col=0;col<10;++col)c.rect(11+col*8,44+row*8,6,6,1,85);
    c.rect(27,76,45,6,1,85);c.rect(11,76,12,6,1,85);c.rect(76,76,18,6,1,85);
    c.rect(103,48,20,35,10,175);c.rect(104,46,18,35,9,235);
    c.line(113,46,113,60,1,65);c.rect(111,49,4,8,2,85);
    return c;
}
inline Canvas glyph(char kind,bool keycap) {
    Canvas c(32,32);
    if(keycap)c.rect(2,5,28,22,4,240);
    else c.ellipse(16,16,13,13,240);
    if(keycap&&kind=='T'){c.letter('T',9,16,1,20);c.letter('A',16,16,1,20);c.letter('B',23,16,1,20);}
    else c.symbol(kind,16,16,8,20);
    return c;
}
inline uint64_t hash(const std::vector<uint8_t>& b) {
    uint64_t h=UINT64_C(14695981039346656037);
    for(auto v:b)h=(h^v)*UINT64_C(1099511628211);
    return h;
}
// Each verified slot has CI8 color (8x4 tiles), a private IA8 palette,
// and CMPR alpha (8x8 macroblocks, 4x4 subblocks). Use only binary
// alpha endpoints, preserving the original byte count and metadata.
inline bool encode(std::vector<uint8_t>& b,size_t palette,size_t color,const Canvas& c) {
    const size_t n=size_t(c.w)*c.h;
    if(c.w%8||c.h%8||palette+512>b.size()||color+n+n/2>b.size())return false;
    for(unsigned i=0;i<256;++i){b[palette+i*2]=uint8_t(i);b[palette+i*2+1]=uint8_t(i);}
    size_t pos=color;
    for(int y=0;y<c.h;y+=4)for(int x=0;x<c.w;x+=8)
        for(int j=0;j<4;++j)for(int i=0;i<8;++i)b[pos++]=c.p[size_t(y+j)*c.w+x+i].gray;
    for(int y=0;y<c.h;y+=8)for(int x=0;x<c.w;x+=8)
        for(int dy:{0,4})for(int dx:{0,4}){
            b[pos++]=255;b[pos++]=255;b[pos++]=0;b[pos++]=0;
            for(int j=0;j<4;++j){
                uint8_t v=0;
                for(int i=0;i<4;++i) {
                    v=uint8_t((v<<2)|(c.p[size_t(y+dy+j)*c.w+x+dx+i].alpha?0:1));
                }
                b[pos++]=v;
            }
        }
    return true;
}
inline std::string mode() {
    const char* m=std::getenv("NITRO_PC_ART");
    if(!m)return {};
    const std::string s=m;
    if(s=="xbox"||s=="ps4"){
        const char* pad=std::getenv("NITRO_PC_GAMEPAD");
        return pad&&std::strcmp(pad,"1")==0?s:std::string{};
    }
    if(s=="keyboard"){
        const char* kb=std::getenv("NITRO_PC_NUNCHUK");
        const char* profile=std::getenv("NITRO_PC_PROMPTS");
        return kb&&std::strcmp(kb,"1")==0&&profile&&(!std::strcmp(profile,"arrows")||!std::strcmp(profile,"wasd"))?s:std::string{};
    }
    return {};
}
struct Overlay {
    std::string path; std::vector<uint8_t> bytes;
    void read(const std::string& p,uint64_t offset,uint8_t* out,size_t count) const {
        if(path!=p||offset>=bytes.size())return;
        std::memcpy(out,bytes.data()+size_t(offset),std::min(count,bytes.size()-size_t(offset)));
    }
};
inline Overlay diagrams, glyphs;
inline bool prepare_diagrams(std::string path,std::vector<uint8_t> b,const std::string& m) {
    diagrams={};
    if((m!="keyboard"&&m!="xbox"&&m!="ps4")||b.size()!=841472||hash(b)!=UINT64_C(0xb4e4a70dfb9dd190))return false;
    if(!encode(b,m=="keyboard"?0x4f00:0x4b00,m=="keyboard"?0x55400:0x49400,m=="keyboard"?keyboard():controller(m=="ps4")))return false;
    diagrams={std::move(path),std::move(b)};return true;
}
inline bool prepare_glyphs(std::string path,std::vector<uint8_t> b,const std::string& m) {
    glyphs={};
    if((m!="keyboard"&&m!="xbox"&&m!="ps4")||b.size()!=59776||hash(b)!=UINT64_C(0xd78ec66e722c2ce1))return false;
    auto put=[&](size_t p,size_t c,char g){return encode(b,p,c,glyph(g,m=="keyboard"));};
    if(m=="keyboard"){
        // Only known Remote A/B and plus/minus glyphs. Custom labels remain original.
        if(!put(0x4780,0xc580,'e')||!put(0x3780,0x8380,'b')||!put(0x2780,0x5380,'R')||!put(0x4180,0xa180,'T'))return false;
    }else{
        bool ps=m=="ps4";
        // Known Classic a/b/x/y glyphs. Original Wii-only glyphs untouched.
        if(!put(0x3380,0x7780,ps?'x':'A')||!put(0x4b80,0xd180,ps?'o':'B')||
           !put(0x4580,0xbf80,ps?'s':'X')||!put(0x3580,0x7d80,ps?'t':'Y'))return false;
    }
    glyphs={std::move(path),std::move(b)};return true;
}
}
