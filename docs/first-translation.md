# First retail translation and native linkcheck

2026-12-06. WiiKit a60fb59 owner archive, retail DOL SHA-256 matches reconnaissance.

The original global discovery repeatedly traverses every code region. A bounded 15-second run reached round 27 and 33,136 units. The new implementation isolates each initial untrimmed unit boundary and retains its original seeds, using WiiKit's existing partition and reachability functions. New cuts stay within the original unit; the terminating boundary remains stable. Synthetic differential regression: 1,000 deterministic randomized cases, exact original/optimized units and inner entries matched. The full retail original algorithm has not been run to convergence; this is not a full-image equivalence proof.

Measured optimized discovery: 7.265 s; 35,086 units, 43 inner entries, 35,129 seeds, 735 maximum local rounds, 42,701 unit scans, 14,517 data pointers into code (258 to unreached code). Generation from discovered units: 10.0 s.

```
units            35086 (0 gaps)
entries          35135 (49 inside units)
instructions     1313181
switch tables    237 resolved, 2 unresolved
bad targets      0
hooks            0 functions, 0 data symbols
unsupported      {'.long': 171}
files            163
time             10.0 s
```

All 163 translation units, the generated tables/hooks/RSO units and WiiKit core/memory/RSO/stub/linkcheck compiled with clang++ 17.0.0, C++20, -O0 on Linux x86-64. The actual host executable printed:

```
linked 35135 recompiled functions; first 80004000, last 805398A4
```

This verifies native compilation and linkage, not execution of guest instructions, hardware support, correctness of discovered boundaries, Windows linking or gameplay. The 171 .long instances may include embedded data/padding or unsupported instructions and must be investigated. No named SDK hooks yet, and two switch tables are unresolved.

## Reproduction
From the repository root, assuming the pinned archive is extracted to /private/toolchain/wiikit and the actual retail DOL is supplied privately:

```sh
export PYTHONPATH=/private/toolchain
python tools/test_fast_discover.py
python tools/translate_retail.py /private/retail.dol /private/generated-retail
python tools/linkcheck.py /private/generated-retail /private/toolchain/wiikit /private/linkcheck --jobs 4
```

The wrappers package the tested manual commands; full wrapper invocation has not yet been rerun. No original executable or derived generated source is committed. Next gate: validated SDK signature identification, switch table and .long audit, SDL3 real runtime build, then trace-guided boot.
