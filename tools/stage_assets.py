#!/usr/bin/env python3
"""Stage owner-local transfers into the original disc tree, refusing ambiguity."""
import argparse
from collections import defaultdict
import hashlib
import os
from pathlib import Path
import shutil
import tempfile
from audit_disc import inventory


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            h.update(block)
    return h.digest()


def index(fst):
    paths, names = {}, defaultdict(list)
    for path, _, size in inventory(fst):
        key = path.as_posix()
        if key in paths:
            raise ValueError(f'duplicate FST path: {key}')
        paths[key] = size
        names[(path.name.casefold(), size)].append(key)
    return paths, names


def choose(src, paths, names, explicit=None):
    if not src.is_file():
        raise ValueError(f'not a file: {src}')
    size = src.stat().st_size
    if explicit is not None:
        if explicit not in paths or paths[explicit] != size:
            raise ValueError(f'unknown FST path or wrong size: {explicit}')
        return explicit
    # The transfer connector can append .bin to arbitrary file extensions.
    candidates = {src.name.casefold()}
    if src.name.lower().endswith('.bin'):
        candidates.add(src.name[:-4].casefold())
    matches = sorted({p for n in candidates for p in names.get((n, size), ())})
    if len(matches) != 1:
        raise ValueError(f'{src.name}: {len(matches)} matches; specify --dest: {", ".join(matches)}')
    return matches[0]


def stage(src, root, rel, size):
    dst = root / rel
    if not dst.resolve().is_relative_to(root.resolve()) or dst.is_symlink():
        raise ValueError(f'unsafe destination: {rel}')
    if dst.exists():
        if dst.is_file() and dst.stat().st_size == size and digest(src) == digest(dst):
            return 'unchanged'
        raise ValueError(f'refusing to overwrite: {rel}')
    dst.parent.mkdir(parents=True, exist_ok=True)
    # Publish only a complete file, with an exclusive hardlink. If the target
    # filesystem does not support hardlinks, report failure rather than overwrite.
    fd, name = tempfile.mkstemp(prefix='.stage-', dir=dst.parent)
    tmp = Path(name)
    try:
        with os.fdopen(fd, 'wb') as out, src.open('rb') as inp:
            shutil.copyfileobj(inp, out, length=1024 * 1024)
        if tmp.stat().st_size != size or digest(tmp) != digest(src):
            raise ValueError(f'copy verification failed: {rel}')
        os.link(tmp, dst)
    finally:
        tmp.unlink(missing_ok=True)
    return 'staged'


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('disc', type=Path)
    p.add_argument('source', type=Path, nargs='+')
    p.add_argument('--dest', help='exact FST path for one source; no files/ prefix')
    p.add_argument('--dry-run', action='store_true')
    a = p.parse_args()
    if a.dest and len(a.source) != 1:
        p.error('--dest requires exactly one source')
    try:
        paths, names = index((a.disc / 'sys/fst.bin').read_bytes())
        plan = [(src, choose(src, paths, names, a.dest)) for src in a.source]
        if len({rel for _, rel in plan}) != len(plan):
            raise ValueError('multiple sources resolve to the same FST path')
        for src, rel in plan:
            result = 'planned' if a.dry_run else stage(src, a.disc/'files', rel, paths[rel])
            print(f'{result}: {src.name} -> {rel} ({paths[rel]} bytes)')
        return 0
    except (OSError, ValueError) as e:
        p.exit(1, f'{e}\n')


if __name__ == '__main__':
    raise SystemExit(main())
