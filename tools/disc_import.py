#!/usr/bin/env python3
"""Read an owner's Wii image and extract only the supported retail file tree."""
import argparse
import hashlib
import io
import os
from pathlib import Path, PureWindowsPath
import shutil
import sys

from audit_disc import inventory

RETAIL_HASH = '5c5dc9726bf1ed9bf98e97f9aa767d0a7ee29df85afef530c45079250bc3f98f'
LIMIT = 32 * 1024 * 1024
BLOCK = 1024 * 1024


def exact(volume, offset, size, limit):
    if offset < 0 or size < 0 or offset + size > limit:
        raise ValueError('Disc read outside the DATA partition')
    data = volume.read(offset, size)
    if len(data) != size:
        raise ValueError('Truncated disc image')
    return data


def safe_relative(path):
    for name in path.parts:
        w = PureWindowsPath(name)
        if (name in ('', '.', '..') or name.endswith(('.', ' ')) or
                any(ord(c) < 32 or ord(c) >= 127 or c in '<>:"/\\|?*' for c in name)
                or w.is_reserved()):
            raise ValueError(f'Unsafe disc path: {path}')
    return path


def prepare(volume, limit, expected_hash=RETAIL_HASH):
    b = volume.boot()
    boot = b['raw']
    if len(boot) != 0x440 or boot[:6] != b'R7XE69':
        raise ValueError('Expected retail R7XE69 Wii game')
    # Inspect the DOL header directly, before reading any potentially large data.
    import struct
    h = exact(volume, b['dol'], 0x100, limit)
    offsets, sizes = struct.unpack_from('>18I', h), struct.unpack_from('>18I', h, 0x90)
    length = max((o + s for o, s in zip(offsets, sizes) if s), default=0)
    if not 0x100 <= length <= LIMIT:
        raise ValueError('Invalid DOL size')
    dol = exact(volume, b['dol'], length, limit)
    if hashlib.sha256(dol).hexdigest() != expected_hash:
        raise ValueError('Unsupported main.dol revision')
    if not 12 <= b['fst_size'] <= LIMIT:
        raise ValueError('Invalid FST size')
    fst = exact(volume, b['fst'], b['fst_size'], limit)
    app = exact(volume, 0x2440, 0x20, limit)
    app_size = 0x20 + sum(struct.unpack_from('>II', app, 0x14))
    if app_size > LIMIT:
        raise ValueError('Invalid apploader size')
    system = {'boot.bin': boot, 'bi2.bin': exact(volume, 0x440, 0x2000, limit),
              'main.dol': dol, 'fst.bin': fst,
              'apploader.img': exact(volume, 0x2440, app_size, limit)}
    # WiiKit ios_init requires the original DATA partition ticket and TMD.
    # boot_disc also reads the TMD and optional disc region.
    ticket, tmd = volume.ticket, volume.tmd
    if len(ticket) != 0x2a4 or not 0x1e4 <= len(tmd) <= LIMIT:
        raise ValueError('Missing or truncated Wii partition ticket/TMD')
    system = {'sys/' + name: data for name, data in system.items()}
    system.update({'ticket.bin': ticket, 'tmd.bin': tmd})
    if getattr(volume, 'disc', None) is not None:
        volume.disc.seek(0)
        header = volume.disc.read(0x100)
        volume.disc.seek(0x4e000)
        region = volume.disc.read(0x20)
        if len(header) != 0x100 or len(region) != 0x20:
            raise ValueError('Truncated disc header/region')
        system.update({'disc/header.bin': header, 'disc/region.bin': region})
    files = []
    seen = set()
    for rel, offset, size in inventory(fst):
        rel = safe_relative(rel)
        key = rel.as_posix().casefold()
        if key in seen or offset + size > limit:
            raise ValueError(f'Duplicate path or invalid file extent: {rel}')
        seen.add(key)
        files.append((rel, offset, size))
    if not files:
        raise ValueError('Empty retail FST')
    # Detect file/directory conflicts before writing anything.
    for rel, _, _ in files:
        if any(p.as_posix().casefold() in seen for p in rel.parents if p != Path('.')):
            raise ValueError(f'Conflicting file path: {rel}')
    return system, files


def extract_volume(volume, limit, destination, progress, expected_hash=RETAIL_HASH):
    system, files = prepare(volume, limit, expected_hash)
    total = sum(len(x) for x in system.values()) + sum(s for _, _, s in files)
    if destination.exists():
        raise ValueError('Extraction destination already exists')
    if shutil.disk_usage(destination.parent).free < total:
        raise ValueError('Not enough free disk space')
    destination.mkdir()
    try:
        done = 0
        for name, data in system.items():
            path = destination / name
            path.parent.mkdir(parents=True, exist_ok=True)
            with path.open('xb') as out:
                out.write(data)
            done += len(data)
        previous = -1
        for rel, offset, size in files:
            dst = destination / 'files' / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            with dst.open('xb') as out:
                remaining = size
                while remaining:
                    n = min(BLOCK, remaining)
                    out.write(exact(volume, offset, n, limit))
                    offset += n
                    remaining -= n
                    done += n
                    pct = min(99, done * 99 // total)
                    if pct != previous:
                        progress(pct, rel.as_posix())
                        previous = pct
        progress(100, 'Extraction complete')
    except BaseException:
        shutil.rmtree(destination)
        raise


def dependencies():
    # WiiKit's pinned RVZ reader supports Python 3.14 zstd by default.
    # Supply a bounded zstandard adapter for the frozen CPython 3.12 build.
    from wiikit import disc, rvz, aes
    import zstandard
    if aes._AES is None:
        raise RuntimeError('Missing accelerated AES backend')
    class Zstd:
        @staticmethod
        def decompress(data):
            with zstandard.ZstdDecompressor().stream_reader(io.BytesIO(data)) as reader:
                out = reader.read(128 * 1024 * 1024 + 1)
            if len(out) > 128 * 1024 * 1024:
                raise ValueError('Oversized RVZ decompression block')
            return out
    rvz._zstd = Zstd
    return disc, rvz, aes, zstandard


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('image', nargs='?', type=Path)
    parser.add_argument('destination', nargs='?', type=Path)
    parser.add_argument('--self-test', action='store_true')
    args = parser.parse_args()
    try:
        disc, rvz, aes, zstd = dependencies()
        if args.self_test:
            data = b'Nitro extractor test'
            assert rvz._zstd.decompress(zstd.ZstdCompressor().compress(data)) == data
            assert aes.cbc_decrypt(bytes(16), bytes(16), bytes.fromhex('66e94bd4ef8a2c3b884cfa59ca342b2e')) == bytes(16)
            print('NITRO_DISC_IMPORT_SELF_TEST_OK', flush=True)
            return 0
        if not args.image or not args.destination:
            raise ValueError('Supply image and new destination')
        if args.image.suffix.lower() not in ('.iso', '.wbfs', '.rvz', '.wia'):
            raise ValueError('Unsupported image extension')
        source = args.image.resolve(strict=True)
        dest = args.destination.resolve()
        if source == dest or dest in source.parents:
            raise ValueError('Unsafe destination')
        handle = disc.open_disc(str(source))
        try:
            info = disc.header(handle)
            if not info['wii'] or info['game_id'] != 'R7XE69':
                raise ValueError('Expected North American retail Nitro (R7XE69)')
            parts = [off for off, kind in disc.partitions(handle) if kind == 'DATA']
            if len(parts) != 1:
                raise ValueError('Expected exactly one DATA partition')
            volume = disc.Partition(handle, parts[0])
            limit = volume.data_size // disc.CLUSTER * disc.PAYLOAD
            extract_volume(volume, limit, dest,
                           lambda pct, text: print(f'PROGRESS\t{pct}\t{text}', flush=True))
        finally:
            handle.close()
        return 0
    except Exception as exc:
        print(f'NITRO_DISC_IMPORT_FAILED: {exc}', file=sys.stderr, flush=True)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
