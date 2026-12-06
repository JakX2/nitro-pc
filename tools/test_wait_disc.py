#!/usr/bin/env python3
"""Linux host regression tests for the generated strict/wait disc reader."""
import argparse
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import time

HARNESS = r'''
#include "disc.h"
#include <cstdio>
#include <cstdlib>
#include <cstdarg>
#include <cstring>
void rt_log(const char* fmt, ...) {
    va_list v; va_start(v,fmt); vfprintf(stderr,fmt,v); va_end(v); fputc('\n',stderr);
}
[[noreturn]] void rt_die(const char* fmt, ...) {
    va_list v; va_start(v,fmt); vfprintf(stderr,fmt,v); va_end(v); fputc('\n',stderr); std::exit(19);
}
int main(int argc,char** argv){
    if(argc!=2 || !disc_open(argv[1])) return 2;
    char data[4]={};
    if(disc_read(0x10000,data,4)!=4) return 3;
    return std::memcmp(data,"ABCD",4)==0?0:4;
}
'''

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('wiikit', type=Path)
    p.add_argument('--cxx', default='clang++')
    a = p.parse_args()
    tools = Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory() as d:
        root = Path(d)
        strict, wait = root/'strict.cpp', root/'wait.cpp'
        subprocess.run([sys.executable, str(tools/'strict_disc.py'), str(a.wiikit/'runtime/disc.cpp'), str(strict)], check=True)
        subprocess.run([sys.executable, str(tools/'wait_disc.py'), str(strict), str(wait)], check=True)
        (root/'harness.cpp').write_text(HARNESS)
        exe = root/'test'
        subprocess.run([a.cxx,'-std=c++20','-pthread','-I'+str(a.wiikit/'runtime'),str(wait),str(root/'harness.cpp'),'-o',str(exe)],check=True)
        disc=root/'disc'
        (disc/'sys').mkdir(parents=True)
        (disc/'files').mkdir()
        boot=bytearray(0x440)
        struct.pack_into('>II',boot,0x420,0x1000,0x2000)
        (disc/'sys/boot.bin').write_bytes(boot)
        (disc/'sys/fst.bin').write_bytes(struct.pack('>6I',0x01000000,0,2,1,0x4000,4)+b'\0asset.bin\0')
        path=disc/'files/asset.bin'
        env=dict(os.environ,WIIKIT_STRICT_DISC='1')
        def run(value):
            return subprocess.Popen([str(exe),str(disc)],env=dict(env,NITRO_DISC_WAIT_SECONDS=value),stderr=subprocess.PIPE,text=True)
        def finish(proc, expected):
            _, log=proc.communicate(timeout=6)
            assert proc.returncode==expected,(proc.returncode,log)
            return log
        assert 'missing file' in finish(run('0'),19)
        assert 'nitro disc wait:' in finish(run('1'),19)
        proc=run('3')
        try:
            time.sleep(.25)
            path.write_bytes(b'AB')
            time.sleep(.3)
            assert proc.poll() is None
            tmp=path.with_suffix('.tmp')
            tmp.write_bytes(b'ABCD')
            tmp.replace(path)
            assert 'nitro disc resumed:' in finish(proc,0)
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait()
        finish(run('0'),0)
        path.unlink()
        assert 'nitro disc wait:' not in finish(run('121'),19)
        print('5 wait-disc tests passed')

if __name__ == '__main__':
    main()
