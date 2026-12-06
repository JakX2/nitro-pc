#!/usr/bin/env python3
"""Generate retail code with four cross-checked startup SDK hooks."""
import argparse
import hashlib
from pathlib import Path
import struct
from wiikit.dol import Image, Symbol
from wiikit.recomp import __main__ as r
from fast_discover import discover
from translate_retail import RETAIL_SHA256

REFERENCE_SHA = "fd9681f2b06e961667bcad2eea6aaf6c762e0f30d666376d1ebb5f2946455ab0"
# Offsets of differing words, verified as address/immediate or branch relocation.
HOOKS = {
    "OSSaveContext": (0x8050e86c, 128, ()),
    "OSLoadContext": (0x8050e8ec, 216, (0x0, 0x8, 0x14, 0x18)),
    "OSCreateThread": (0x80515fe8, 620, (0x10,0x88,0x8c,0x94,0xc0,0xc4,0xc8,0xfc,0x24c,0x258)),
    "RealMode": (0x80513a70, 24, ()),
}

def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def verified_names(ref, target, units):
    bounds = dict(units)
    names = {}
    for name, (addr, size, expected) in HOOKS.items():
        sym = ref.by_name[name]
        if sym.size != size or bounds.get(addr) != addr + size:
            raise ValueError(f"{name}: unexpected function extent")
        old, new = ref.read(sym.addr, size), target.read(addr, size)
        diffs = tuple(i for i in range(0,size,4) if old[i:i+4] != new[i:i+4])
        if diffs != expected:
            raise ValueError(f"{name}: unexpected word differences")
        for i in diffs:
            a,b = struct.unpack_from(">I",old,i)[0],struct.unpack_from(">I",new,i)[0]
            mask = 0xfc000003 if a>>26 == 18 else 0xffff0000
            if (a & mask) != (b & mask):
                raise ValueError(f"{name}: unexpected opcode/operand change")
        names[addr] = name
    return names

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("dol",type=Path)
    p.add_argument("undercover_elf",type=Path)
    p.add_argument("out",type=Path)
    a = p.parse_args()
    if digest(a.dol)!=RETAIL_SHA256 or digest(a.undercover_elf)!=REFERENCE_SHA:
        p.error("unexpected input digest")
    if a.out.exists():
        p.error("output directory must be new")
    img,ref = Image(str(a.dol)),Image(str(a.undercover_elf))
    units,_ = discover(img)
    names = verified_names(ref,img,units)
    img.symbols = [Symbol(s,e-s,1,2,'.text',names.get(s,f'fn_{s:08X}')) for s,e in units]
    img._sym_addrs = [s.addr for s in img.symbols]
    img.by_name = {s.name:s for s in img.symbols}
    r.generate(img,str(a.out),comments=False,hook_files=[str(Path(r.RUNTIME)/'hooks.txt')])
if __name__=="__main__":
    main()
