#!/usr/bin/env python3
"""Prepare and build the Nitro native executable from private owner data."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT / 'tools'
PIN = 'a60fb598e1e1482be8e674187b088bc5a81cd4f4'


def run(stage, args, work, env):
    log = work / (stage + '.private.log')
    print(f'{stage}: {log}', flush=True)
    with log.open('wb') as out:
        result = subprocess.run([str(x) for x in args], cwd=ROOT, env=env,
                                stdout=out, stderr=subprocess.STDOUT)
    if result.returncode:
        raise RuntimeError(f'{stage} failed (exit {result.returncode}); see {log}')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--disc', type=Path, required=True)
    p.add_argument('--wiikit', type=Path, required=True)
    p.add_argument('--work', type=Path, required=True)
    p.add_argument('--sdl3-dir', type=Path)
    p.add_argument('--gl-include', type=Path)
    p.add_argument('--windows-icon', type=Path, help='optional owner-supplied .ico for nitro.exe')
    p.add_argument('--audio-experiment', action='store_true', help='prepare the fingerprint-checked AID guard and buffer controls')
    p.add_argument('--cxx', default='clang++')
    p.add_argument('--jobs', type=int, default=4)
    p.add_argument('--config', choices=['Debug', 'Release', 'RelWithDebInfo'], default='Debug')
    p.add_argument('--allow-partial-disc', action='store_true', help='research only: still reject malformed FSTs')
    p.add_argument('--configure-only', action='store_true')
    a = p.parse_args()
    disc, wiikit, work = (x.resolve() for x in (a.disc, a.wiikit, a.work))
    if a.jobs < 1 or work.exists() or work.is_relative_to(ROOT):
        p.error('jobs must be positive and work must be a new directory outside the checkout')
    if a.windows_icon and (not a.windows_icon.is_file() or a.windows_icon.suffix.lower() != '.ico'):
        p.error('--windows-icon must name an existing .ico file')
    if wiikit.name != 'wiikit' or not (wiikit/'runtime'/'rt.h').is_file():
        p.error('expected the pinned source directory named wiikit')
    for name in ['main.dol', 'fst.bin', 'boot.bin', 'bi2.bin', 'apploader.img']:
        if not (disc/'sys'/name).is_file():
            p.error(f'missing system file: {name}')
    if (wiikit/'.git').exists():
        rev = subprocess.check_output(['git', '-C', str(wiikit), 'rev-parse', 'HEAD'], text=True).strip()
        if rev != PIN:
            p.error('unexpected WiiKit commit')
    work.mkdir(parents=True)
    env = os.environ.copy()
    env['PYTHONPATH'] = str(wiikit.parent)
    env['PYTHONNOUSERSITE'] = '1'
    py = sys.executable
    try:
        audit = subprocess.run([py, str(TOOLS/'audit_disc.py'), str(disc)], capture_output=True, text=True, env=env)
        (work/'audit.private.log').write_text(audit.stdout+audit.stderr, encoding='utf-8')
        print(audit.stdout.strip(), flush=True)
        if audit.returncode and (audit.returncode != 1 or not a.allow_partial_disc):
            raise RuntimeError('disc audit failed; see audit.private.log')
        if audit.returncode:
            if not re.search(r'wrong_size=0\b', audit.stdout):
                raise RuntimeError('wrong-sized assets are not permitted')
            print('WARNING: partial extract, research only', flush=True)
        cache, gen, patches, build = (work/x for x in ('cache.json', 'generated', 'patches', 'build'))
        patches.mkdir()
        for script, name in [('cp_first.py', 'hw.cpp'), ('strict_disc.py', 'disc.cpp'), ('queue_diagnostics.py', 'video.cpp')]:
            run('patch-'+name, [py, TOOLS/script, wiikit/'runtime'/name, patches/name], work, env)
        run('discover', [py, TOOLS/'make_discovery_cache.py', disc/'sys/main.dol', cache], work, env)
        run('translate', [py, TOOLS/'translate_input_expanded.py', disc/'sys/main.dol', cache, gen], work, env)
        report = (gen/'report.txt').read_text(encoding='utf-8')
        for pattern in [r'^units\s+35086 \(0 gaps\)$', r'^entries\s+35135 \(49 inside units\)$', r'^hooks\s+31 functions, 0 data symbols$', r'^bad targets\s+0$', r'^files\s+163$']:
            if not re.search(pattern, report, re.M):
                raise RuntimeError('translation report differs from the tested baseline')
        if a.audio_experiment:
            run('prepare-audio', [py, TOOLS/'prepare_audio_experiment.py', '--generated', gen,
                                  '--patches', patches, '--wiikit', wiikit], work, env)
        cmd = ['cmake', '-S', gen, '-B', build, '-G', 'Ninja', '-DCMAKE_CXX_COMPILER='+a.cxx,
               '-DCMAKE_BUILD_TYPE='+a.config, '-DWIIKIT_EXTRA='+str(ROOT/'runtime/nitro_extra.cmake'),
               '-DNITRO_RUNTIME_PATCH_DIR='+str(patches)]
        if a.sdl3_dir:
            cmd.append('-DSDL3_DIR='+str(a.sdl3_dir.resolve()))
        if a.gl_include:
            cmd.append('-DNITRO_GL_INCLUDE_DIR='+str(a.gl_include.resolve()))
        if a.windows_icon:
            cmd.append('-DNITRO_WINDOWS_ICON='+str(a.windows_icon.resolve()))
        run('configure', cmd, work, env)
        if a.configure_only:
            print('NITRO_CONFIGURE_OK (native compilation not attempted)')
            return 0
        run('build', ['cmake', '--build', build, '--target', 'wiiboot', '--parallel', a.jobs], work, env)
        exe = build/('nitro.exe' if os.name == 'nt' else 'wiiboot')
        if not exe.is_file() or exe.stat().st_size == 0:
            raise RuntimeError('missing native executable')
        print(f'NITRO_BUILD_OK {exe}; boot not attempted')
        return 0
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        print(f'NITRO_BUILD_FAILED: {exc}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
