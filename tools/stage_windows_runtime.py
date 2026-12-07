#!/usr/bin/env python3
"""Stage imported non-system DLLs for an owner-local Windows Nitro build.

Uses the CLANG64 toolchain's llvm-objdump to inspect the actual executable
and transitive DLLs. Never copies Windows system DLLs or overwrites a file.
"""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

DLL = re.compile(r'^\s*DLL Name:\s*(.*?)\s*$', re.M | re.I)
SAFE_NAME = re.compile(r'[A-Za-z0-9_.+\-]+\.dll', re.I)


def imports(objdump, path):
    result = subprocess.run([str(objdump), '-p', str(path)],
                            capture_output=True, text=True, check=True)
    names = DLL.findall(result.stdout)
    if not names:
        raise ValueError(f'No import table recognized: {path}')
    if any(not SAFE_NAME.fullmatch(n) for n in names):
        raise ValueError(f'Unsafe DLL name in import table: {path}')
    return names


def dlls(directory):
    if not directory.is_dir():
        raise ValueError(f'Missing directory: {directory}')
    found = {}
    for p in directory.iterdir():
        if p.is_file() and p.suffix.lower() == '.dll':
            key = p.name.lower()
            if key in found:
                raise ValueError(f'Ambiguous DLL name in {directory}: {p.name}')
            found[key] = p
    return found


def plan(build, runtime_bin, system_dir, read_imports):
    local, toolchain, system = map(dlls, (build, runtime_bin, system_dir))
    todo = [build / 'nitro.exe', build / 'nitro-pad-capture.exe']
    if any(not p.is_file() for p in todo):
        raise ValueError('Build nitro.exe and nitro-pad-capture.exe first')
    seen = set()
    copy = {}
    while todo:
        path = todo.pop()
        for name in read_imports(path):
            if not SAFE_NAME.fullmatch(name):
                raise ValueError(f'Invalid import: {name}')
            key = name.lower()
            if key in seen:
                continue
            seen.add(key)
            # API-set aliases are resolved by Windows, not portable DLLs.
            if key.startswith(('api-ms-win-', 'ext-ms-win-')) or key in system:
                continue
            if key in local:
                todo.append(local[key])
            elif key in toolchain:
                source = toolchain[key]
                copy[key] = source
                todo.append(source)
            else:
                raise ValueError(f'Unresolved dependency {name} imported by {path.name}')
    return sorted(copy.values(), key=lambda p: p.name.lower())


def publish(source, build):
    dest = build / source.name
    fd, temp = tempfile.mkstemp(prefix='.nitro-dll-', dir=build)
    tmp = Path(temp)
    try:
        with os.fdopen(fd, 'wb') as out, source.open('rb') as inp:
            shutil.copyfileobj(inp, out)
        # Exclusive publication; no overwriting user DLLs.
        os.link(tmp, dest)
    finally:
        tmp.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build', type=Path, required=True)
    parser.add_argument('--runtime-bin', type=Path, required=True)
    parser.add_argument('--objdump', type=Path)
    parser.add_argument('--dry-run', action='store_true')
    args = parser.parse_args()
    try:
        system = os.environ.get('SystemRoot') or os.environ.get('SYSTEMROOT')
        if not system:
            raise ValueError('Run from Windows with SystemRoot set')
        build, runtime = args.build.resolve(), args.runtime_bin.resolve()
        objdump = args.objdump or runtime / 'llvm-objdump.exe'
        if not objdump.is_file():
            raise ValueError(f'Missing LLVM PE inspection tool: {objdump}')
        sources = plan(build, runtime, Path(system) / 'System32',
                       lambda path: imports(objdump, path))
        for source in sources:
            if not args.dry_run:
                publish(source, build)
            print(f'{"Would stage" if args.dry_run else "Staged"}: {source.name}')
        print(f'{"Planned" if args.dry_run else "Staged"} {len(sources)} DLL(s); explicit imports resolved')
        return 0
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        parser.exit(1, f'NITRO_RUNTIME_STAGE_FAILED: {exc}\n')


if __name__ == '__main__':
    raise SystemExit(main())
