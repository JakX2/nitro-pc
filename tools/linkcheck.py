#!/usr/bin/env python3
"""Linux host-only linkcheck; does not execute guest code or Wii hardware."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("generated", type=Path)
    p.add_argument("wiikit", type=Path)
    p.add_argument("work", type=Path)
    p.add_argument("--jobs", type=int, default=4)
    p.add_argument("--cxx", default="clang++")
    a = p.parse_args()
    if a.jobs < 1:
        p.error("jobs must be positive")
    gen, rt, work = a.generated.resolve(), a.wiikit.resolve() / "runtime", a.work.resolve()
    if work.exists():
        p.error("work directory must be new")
    units = sorted(gen.glob("recomp_*.cpp"))
    if not units or not (gen/"report.txt").is_file():
        p.error("missing complete translation output")
    work.mkdir(parents=True)
    inputs = [(f, work/(f.stem+".o")) for f in units+[gen/(n+".cpp") for n in ("table","hooks","rso")]]
    inputs += [(rt/(n+".cpp"),work/("rt_"+n+".o")) for n in ("core","mem","rso","services_stub","linkcheck")]
    def compile_one(pair):
        src,obj = pair
        subprocess.run([a.cxx,"-std=c++20","-O0","-Wno-unused-label","-Wno-unused-variable","-I"+str(rt),"-I"+str(gen),"-c",str(src),"-o",str(obj)],check=True)
    with ThreadPoolExecutor(max_workers=a.jobs) as pool:
        list(pool.map(compile_one, inputs))
    exe = work/"linkcheck"
    subprocess.run([a.cxx,"-pthread",*[str(o) for _,o in inputs],"-o",str(exe)],check=True)
    subprocess.run([str(exe)],check=True)

if __name__ == "__main__":
    main()
