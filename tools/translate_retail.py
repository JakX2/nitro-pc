#!/usr/bin/env python3
"""Translate an owner-provided DOL with the pinned WiiKit local discovery."""
import argparse
import hashlib
from pathlib import Path
from wiikit.dol import Image, Symbol
from wiikit.recomp import __main__ as r
from fast_discover import discover

RETAIL_SHA256 = "5c5dc9726bf1ed9bf98e97f9aa767d0a7ee29df85afef530c45079250bc3f98f"

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("dol", type=Path)
    p.add_argument("out", type=Path)
    args = p.parse_args()
    if hashlib.sha256(args.dol.read_bytes()).hexdigest() != RETAIL_SHA256:
        p.error("unexpected retail DOL SHA-256")
    if args.out.exists():
        p.error("output directory must be new")
    img = Image(str(args.dol))
    units, inner = discover(img)
    img.symbols = [Symbol(a,e-a,1,2,'.text',f'fn_{a:08X}') for a,e in units]
    img._sym_addrs = [s.addr for s in img.symbols]
    img.by_name = {s.name:s for s in img.symbols}
    r.generate(img, str(args.out), comments=False, hook_files=[str(Path(r.RUNTIME)/'hooks.txt')])

if __name__ == "__main__":
    main()
