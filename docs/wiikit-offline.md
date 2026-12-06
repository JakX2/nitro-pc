# Offline WiiKit baseline

The owner-provided wiikit-main.zip is readable and its ZIP comment names the expected upstream revision a60fb598e1e1482be8e674187b088bc5a81cd4f4. Archive SHA-256: ed6e3bf3148802e1446ad6295e72462c263e72004def28c6dc499e36791858db. This identifies the supplied archive; it is not an independent verification of every upstream file.

Extract into a directory named wiikit. From its parent, with Python:

    python -m wiikit.recomp /path/to/retail/sys/main.dol --out /private/generated-retail --no-comments

The retail input SHA-256 matches the reconnaissance baseline. No symbol names or game-specific hooks were supplied. The first unmodified translation attempt exceeded the local execution timeout without emitting generated C++ or a report. A separate bounded diagnostic invocation of discover.discover() demonstrated progress through the fixed-point unit discovery: initial 27,468 candidate units, 32,784 at the fifteenth observed round, with 37 new cuts in that round. These are provisional counts, not a completed function inventory. No native translation or link is established. The trace showed time in the repeated _units pass, not an exception.

Next: instrument the discovery fixed point and measure convergence; verify any optimization against the original algorithm on small fixtures and identical completed inputs. Obtain SDK names by validated signatures before expecting runtime hooks to work. SDL3 is not installed in the current Linux analysis container; the supplied SDL source archive may support a later offline build. No owner game data or generated translation is committed.
