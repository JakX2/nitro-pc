#!/usr/bin/env python3
"""Build a PRIVATE, owner-local Windows installer from an existing Nitro build.

Never fetches retail files or uploads artifacts. Use a new directory outside
the checkout for the staging payload and output. Stage DLLs first.
"""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from audit_disc import inventory
from stage_windows_runtime import imports, plan

REPO = Path(__file__).resolve().parents[1]
DOL_SHA256 = '5c5dc9726bf1ed9bf98e97f9aa767d0a7ee29df85afef530c45079250bc3f98f'
SYS = ('main.dol', 'fst.bin', 'boot.bin', 'bi2.bin', 'apploader.img')
LAUNCHER = (
    'nitro_launcher.ps1', 'nitro_control_schemes.ps1',
    'nitro_custom_bindings.ps1', 'nitro_custom_pad.ps1',
    'nitro_pad_capture.ps1', 'NitroKeyCapture.cs',
    'nitro_keys_arrows.txt', 'nitro_keys_wasd.txt', 'nitro_keys_wii_classic.txt',
)
FONTS = ('font_western.bin', 'font_japanese.bin', 'dsp_coef.bin')


def sha256(path):
    digest = hashlib.sha256()
    with path.open('rb') as src:
        for chunk in iter(lambda: src.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def require_file(path, root, size=None, allow_empty=False):
    if (not path.is_file() or path.is_symlink() or
            not path.resolve().is_relative_to(root.resolve())):
        raise ValueError(f'Missing or unsafe file: {path}')
    actual = path.stat().st_size
    if (size is not None and actual != size) or (not allow_empty and actual == 0):
        raise ValueError(f'Unexpected file size: {path}')
    return path


def disc_files(disc, expected_dol=DOL_SHA256):
    result = []
    for name in SYS:
        src = require_file(disc / 'sys' / name, disc)
        result.append((src, Path('game-data/sys') / name))
    if sha256(disc / 'sys/main.dol') != expected_dol:
        raise ValueError('Unsupported main.dol: expected retail R7XE69')
    with (disc / 'sys/boot.bin').open('rb') as boot:
        if boot.read(6) != b'R7XE69':
            raise ValueError('Unsupported retail disc ID')
    seen = set()
    for rel, _, size in inventory((disc / 'sys/fst.bin').read_bytes()):
        key = rel.as_posix().casefold()
        if key in seen:
            raise ValueError(f'Duplicate disc path: {rel}')
        seen.add(key)
        src = require_file(disc / 'files' / rel, disc, size, allow_empty=True)
        result.append((src, Path('game-data/files') / rel))
    if not seen:
        raise ValueError('Empty retail FST')
    return result


def copy_file(source, dest):
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, dest)
    if source.stat().st_size != dest.stat().st_size:
        raise ValueError(f'Incomplete copy: {source}')


def prepare(root, payload, repo, system_dir, read_imports, expected_dol=DOL_SHA256):
    # All checks before publication. A failed stage leaves no final payload.
    if payload.exists():
        raise ValueError(f'Payload already exists: {payload}')
    build = root / 'build-release/build'
    disc = root / 'nitro unpacked'
    game = disc_files(disc, expected_dol)
    files = [(require_file(build / name, build), Path(name))
             for name in ('nitro.exe', 'nitro-pad-capture.exe')]
    files.append((require_file(root / 'build-release/generated/symbols.tsv', root),
                  Path('symbols.tsv')))
    files.append((require_file(repo / 'Nitro Launcher.cmd', repo), Path('Nitro Launcher.cmd')))
    for name in LAUNCHER:
        files.append((require_file(repo / 'launcher' / name, repo), Path('launcher') / name))
    # Optional owner-local fonts/icon; no automatic download.
    for name in FONTS:
        src = root / 'fonts' / name
        if src.exists():
            files.append((require_file(src, root), Path('fonts') / name))
    icon = root / 'nfsnitro.ico'
    if icon.exists():
        files.append((require_file(icon, root), Path(icon.name)))
    payload.parent.mkdir(parents=True, exist_ok=True)
    temp = Path(tempfile.mkdtemp(prefix='.nitro-payload-', dir=payload.parent))
    try:
        for source, rel in files:
            copy_file(source, temp / rel)
        # Resolve only the transitive imported DLLs already staged in the
        # working build. Fail if any dependency was omitted.
        for source in plan(temp, build, system_dir, read_imports):
            copy_file(require_file(source, build), temp / source.name)
        for source, rel in game:
            copy_file(source, temp / rel)
        if payload.exists():
            raise ValueError(f'Payload appeared during preparation: {payload}')
        temp.rename(payload)
    finally:
        if temp.exists():
            shutil.rmtree(temp)
    return len(game)


def find_iscc(explicit=None):
    if explicit:
        return require_file(explicit.resolve(), explicit.resolve().parent)
    on_path = shutil.which('ISCC.exe')
    if on_path:
        return Path(on_path)
    for var in ('ProgramFiles(x86)', 'ProgramFiles', 'LOCALAPPDATA'):
        base = os.environ.get(var)
        if base:
            for version in ('Inno Setup 6', 'Inno Setup 7', 'Programs/Inno Setup 6', 'Programs/Inno Setup 7'):
                candidate = Path(base) / version / 'ISCC.exe'
                if candidate.is_file():
                    return candidate
    raise ValueError('Install Inno Setup 6.3+ or specify --iscc PATH')


def private_new(path):
    path = path.resolve()
    if path.exists() or path.is_relative_to(REPO):
        raise ValueError(f'Use a new private path outside the repository: {path}')
    return path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path('C:/Nitro'))
    parser.add_argument('--payload', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--runtime-bin', type=Path, default=Path('C:/msys64/clang64/bin'))
    parser.add_argument('--iscc', type=Path)
    parser.add_argument('--prepare-only', action='store_true')
    args = parser.parse_args()
    try:
        root = args.root.resolve()
        payload, output = private_new(args.payload), private_new(args.output)
        if payload.is_relative_to(output) or output.is_relative_to(payload):
            raise ValueError('Payload and output must be separate directories')
        system_root = os.environ.get('SystemRoot') or os.environ.get('SYSTEMROOT')
        if not system_root:
            raise ValueError('Run on Windows')
        objdump = require_file(args.runtime_bin.resolve() / 'llvm-objdump.exe',
                               args.runtime_bin.resolve())
        compiler = None if args.prepare_only else find_iscc(args.iscc)
        count = prepare(root, payload, REPO, Path(system_root) / 'System32',
                        lambda path: imports(objdump, path))
        print(f'NITRO_PAYLOAD_OK: {payload} ({count} retail files; private)', flush=True)
        if not compiler:
            return 0
        output.mkdir(parents=True)
        subprocess.run([str(compiler), f'/DPayloadDir={payload}',
                        f'/O{output}', str(REPO / 'installer/Nitro.iss')], check=True)
        setup = require_file(output / 'Nitro-PC-Preview-Setup.exe', output)
        print(f'NITRO_INSTALLER_OK: {setup} (unsigned, owner-local only)')
        return 0
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        parser.exit(1, f'NITRO_INSTALLER_FAILED: {exc}\n')


if __name__ == '__main__':
    raise SystemExit(main())
