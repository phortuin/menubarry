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

## Barry

**2026-12-10: no more tamagotchi; Barry lives on his own.** The plan made him
a pet to look after: needs (Hunger, Fun, Energy, Clean), sick and Medicine,
the mess, Coffee, Feed, Play. In use, looking after him was a chore that
didn't fit a menu bar companion. He now goes through his day by himself
(asleep, resting, awake, the odd move), reacts to the pointer, to clicks and
to what happens on the Mac, and is livelier for a while after you bother him.
The menu moves to right-click, so a left click is for him.

**2026-12-10: jelly instead of the pill with feet.** From the Blob design
round: of seven options, the stretchy jelly from the sketch (a lump at rest,
a little ghost when he perks up, spreading out when sad). Tried and dropped
along the way: the pill hopping across a widened item while playing (he
jumped sideways at start and end), and petting by clicking repeatedly (the
menu opening and closing felt off); petting is hovering.
