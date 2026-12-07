#!/usr/bin/env python3
"""Summarize one or more Nitro stderr logs, without changing game settings."""
import argparse
import json
from pathlib import Path
import re
from statistics import mean, median

NUM = r'[+-]?(?:\d+(?:\.\d*)?|\.\d+)'
COUNTERS = {
    'guest_ax_misses': re.compile(r'audio: (\d+) blocks without a new AX frame'),
    'host_underruns': re.compile(r'audio: (\d+) underruns'),
    'host_drops': re.compile(r'audio: (\d+) blocks dropped \(the device is behind\)'),
}
DETAIL = re.compile(
    rf'audio: a block without its AX frame \(({NUM}) s\): '
    rf'AI interrupt raised ({NUM}) ms ago, acknowledged ({NUM}) ms ago, '
    rf'last command list ({NUM}) ms ago; DSP control ([0-9A-Fa-f]+), (\d+) mails to the CPU'
)
QUEUE = re.compile(rf'audio: queue ({NUM}) ms \(smoothed ({NUM})\), speed ({NUM})')
CONFIG = re.compile(rf'nitro audio: target ({NUM}) ms; AID guard (on|off)')


def stats(values):
    if not values:
        return None
    return dict(samples=len(values), minimum=min(values), maximum=max(values),
                mean=round(mean(values), 5), median=round(median(values), 5))


def summarize(lines):
    counters = dict.fromkeys(COUNTERS, 0)
    previous = {}
    resets = set()
    times, raised, acknowledged, command, pending = [], [], [], [], []
    queue, smoothed, speed = [], [], []
    config = []
    detailed_count = 0
    controls = {}
    for line in lines:
        for name, regex in COUNTERS.items():
            match = regex.search(line)
            if match:
                value = int(match[1])
                if name in previous and value < previous[name]:
                    resets.add(name)
                previous[name] = value
                counters[name] = max(counters[name], value)
        if 'audio: a block without its AX frame' in line:
            detailed_count += 1
        match = DETAIL.search(line)
        if match:
            tm, ra, ac, cm, cr, mail = match.groups()
            times.append(float(tm))
            raised.append(float(ra))
            acknowledged.append(float(ac))
            command.append(float(cm))
            pending.append(int(mail))
            key = cr.upper()
            controls[key] = controls.get(key, 0) + 1
        match = QUEUE.search(line)
        if match:
            q, s, ratio = map(float, match.groups())
            queue.append(q)
            smoothed.append(s)
            speed.append(ratio)
        match = CONFIG.search(line)
        if match:
            config.append(dict(target_ms=float(match[1]), aid_guard=match[2]))
    counters['guest_ax_misses'] = max(counters['guest_ax_misses'], detailed_count)
    return {
        'configuration_markers': config,
        'counter_lower_bounds': counters,
        'counter_reset_warnings': sorted(resets),
        'guest_ax_detailed_lines': detailed_count,
        'guest_ax_parsed_lines': len(times),
        'guest_ax_first_s': times[0] if times else None,
        'guest_ax_last_s': times[-1] if times else None,
        'ai_interrupt_age_ms': stats(raised),
        'ai_ack_age_ms': stats(acknowledged),
        'command_list_age_ms': stats(command),
        'dsp_control_counts': controls,
        'pending_cpu_mails': stats(pending),
        'host_queue_ms': stats(queue),
        'host_smoothed_queue_ms': stats(smoothed),
        'host_speed_ratio': stats(speed),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('logs', type=Path, nargs='+', help='one stderr log per game session')
    args = parser.parse_args()
    reports = []
    for path in args.logs:
        try:
            with path.open(encoding='utf-8-sig', errors='replace') as source:
                reports.append(dict(log=str(path), **summarize(source)))
        except OSError as exc:
            parser.exit(1, f'{path}: {exc}\n')
    print(json.dumps({
        'note': ('Counters are lower bounds, not exact totals. Missing diagnostics '
                 'are not proof of glitch-free audio. Compare single sessions '
                 'with equal duration and comparable gameplay/settings.'),
        'sessions': reports,
    }, indent=2))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
