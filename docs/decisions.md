# Decision log

## Eyes

**2026-12-10: the eyes move only after the pointer moves.** The plan had
them behave as on the timer, wandering to the pointer every few seconds on
their own. Measured, that cost about 19% of a CPU core with nobody at the
Mac (about 20 new images a second, each followed by AppKit re-snapshotting
the status item, `NSStatusItem _updateReplicants`). Now they rest until the
pointer moves: 0 s of CPU per 15 s while idle, about 1.4 s while following.
Also tried: capping the display link at 30 fps. 20 s of nonstop hopping took
6.9 s of CPU capped against 5.3 s at the display's own rate, so it was
dropped.

## Mac reactions

**2026-12-10: busy reacts to critical memory pressure only.** The plan had
him busy on any memory pressure. On a 16 GB Mac with Firefox open, macOS sits
at warning level most of the day, so he was flustered nearly all the time.
