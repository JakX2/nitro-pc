"""Independent-region fixed-point discovery for WiiKit a60fb59.

The initial global partition cannot merge across an existing unit boundary:
a newly discovered seed is a code word, so the terminating last code word
(or segment end) remains terminating. Retain all original seeds, including
those in trailing padding, within each untrimmed initial boundary.
"""
import bisect
from wiikit import ppc
from wiikit.recomp import discover as d


class BoundedCode:
    def __init__(self, code, end):
        self.code, self.end = code, end

    def __getattr__(self, name):
        return getattr(self.code, name)

    def segment_end(self, a):
        return min(self.code.segment_end(a), self.end)


def initial_seeds(code, img, seeds):
    strong = {a for a in seeds if a in code.words}
    entry = getattr(img, "entry", None)
    if entry in code.words:
        strong.add(entry)
    for a, i in code.ins.items():
        if i.op == 'b' and i.f['LK']:
            t = ppc.branch_target(i, a)
            if t in code.words:
                strong.add(t)
        elif d._is_prologue(i) and d._after_terminator(code, a):
            strong.add(a)
    for lo, hi in code.ranges:
        a = lo
        while a < hi and not code.is_code(a):
            a += 4
        if a < hi:
            strong.add(a)
    return strong


def discover(img, seeds=(), log=print):
    code = d.Code(img)
    strong = initial_seeds(code, img, seeds)
    pointers = d._data_pointers(img, code)
    initial, _ = d._units(code, strong)
    sorted_seeds = sorted(strong)
    result, inner_all, reached = [], set(), set()
    scans, max_rounds = 0, 0
    for n, (s, _) in enumerate(initial):
        end = code.segment_end(s)
        if n+1 < len(initial):
            end = min(end, initial[n+1][0])
        local = set(sorted_seeds[bisect.bisect_left(sorted_seeds,s):bisect.bisect_left(sorted_seeds,end)])
        bounded = BoundedCode(code, end)
        cache = {}
        rounds = 0
        while True:
            rounds += 1
            units, inner = d._units(bounded, local)
            cuts, seen = d._unreached(code, units, inner, cache, pointers)
            if not cuts - local:
                break
            local |= cuts
        max_rounds = max(max_rounds, rounds)
        scans += len(cache)
        result.extend(units)
        inner_all |= inner
        reached |= seen
        strong |= local
    missing = sum(p not in reached and p not in strong for p in pointers)
    log(f'local discover: {len(result)} units, {len(inner_all)} inner entries, {len(strong)} seeds, '
        f'{max_rounds} max local rounds, {scans} scans, {len(pointers)} data pointers into code ({missing} to unreached code)')
    return result, inner_all
