# Menubarry: project notes

Barry, a jelly creature who lives in the macOS menu bar: a cousin of the
little dude in `../menubar-timer`. He goes about his day by himself and reacts
to you and to the Mac. An AppKit status item with a Core Animation view, no
Dock icon, macOS 27. Built from `project.yml` with XcodeGen; the `.xcodeproj`
is generated and not in git. Signed to run locally (no Apple ID).

## Vocabulary

- **Barry**: the creature in the menu bar. The app is **Menubarry**.
- **His day**: the cycle he goes through on his own.
- **Loops**, what he is while nothing happens, on repeat: **asleep**, **on
  his back** (asleep, lopsided, his bulk shifting side to side), **resting**
  (∪ eyes), **awake** (round eyes), **flustered** (the Mac is busy: wide
  eyes, a sweat drop at his temple) and **droopy** (low battery: spread
  out, heavy-lidded but awake, so he never looks asleep).
- **Moves**, once and back to his loop: **waking up**, **falling asleep**,
  **one eye open**, **rolling over** (from on his back to asleep) and
  **rolling back**, **glance**, **perking up** (stretched up like a pear,
  ^^ eyes, a jiggle running through him), **jump**, **backflip** (his face rolls over his back),
  **the combo** (a jump, straight into a backflip, straight into perking up),
  **shaping** (every few minutes while he's awake or resting: one to three
  blobby, lopsided shapes in a row, rolled anew each time and about his own
  size, straining in them, pleased with ^^ or ∪∪ only once he's back; gentle
  inward curves are fine, sharp dents and points never),
  **yawn**, **bothered** (the pointer on him for 5
  seconds: each eye rolls once round, the left clockwise and the right
  counterclockwise, then a giggle with shaking shoulders) and **brrrr** (a third click while
  he's still reacting; the second is another reaction: waves shudder
  through him).
- **Bothered**: a click on him or the pointer moving over him. He wakes if
  asleep and stays **lively** for a while: awake, quicker to move, his eyes
  following the pointer more, like a dog that's been petted. A click while
  he's asleep only gets one eye open; a click while that eye is open wakes
  him drowsy (resting, not lively). The pointer still wakes him properly.
- **Incidents**: things on the Mac that catch his eye: switching apps, and
  starting to type after a pause.
- **The lump**: his outline at rest.

## Rules

- Calm: mostly resting and awake, a move every few minutes. Lively for a
  while after you bother him.
- He doesn't need you: no needs, no care, nothing to keep up. A left click
  is for him; his menu (About, Quit) is on right-click and Control-click.
  With Option held, the menu adds **the debug menu**: what's next in his
  day, Play (any move), Put Him In (any loop) and a speed-up of his day.
- He draws in the menu bar's text colour, with his eyes, mouth and drop cut
  out of him, so he follows a light or dark menu bar.
- His item is as wide as his widest pose, so the icons beside him never shift.
- At rest his bottom lines up with the other icons' in the menu bar. His
  tall moves rise above his 22-point item into the bar's spare height, and on
  a short bar they're squeezed toward his ground just enough to fit.
- He's checked at 1×: on a non-Retina screen a point is one pixel, so no line
  thinner than 1.5 points and no eye smaller than about 4.
- Every outline has the same 16 points in the same order, so poses can flow
  into each other; a new outline must keep that order (see `heavyRight`).
- The design lives in Claude Design, the Blob page, board "8. His day":
  https://claude.ai/artifact/HB67zpZN9ad5fbrFqiJEQW. Its Barry component
  mirrors `Poses.swift`.
- Barry evolving is planned for later. Tried and dropped: the tamagotchi with
  needs and care, the pill with feet (see the decision log).

## Build

Every build is a Release build; regenerate the project first. To build and
install:

```bash
xcodegen
xcodebuild -scheme Menubarry -configuration Release -derivedDataPath build
cp -R build/Build/Products/Release/Menubarry.app /Applications/
```

Tests: `xcodebuild test -scheme Menubarry -derivedDataPath build/tests`.
They compile `Life.swift` and `Poses.swift` in, so a run doesn't launch
the app.

## Code

- `Life.swift`: his day, pure and tested: loops, moves, being bothered, what
  the Mac does, the time of day.
- `Poses.swift`: his outlines, eyes and every loop and move as key poses,
  turned into paths for Core Animation.
- `BarryView.swift`: the view; plays moves in order, then his loop.
- `Gaze.swift`: when his eyes follow the pointer.
- `Mac.swift`: away, busy, battery, app switches, typing after a pause.
- `MenuBar.swift`: the status item, clicks, hover, the right-click menu and
  the 15-second tick.

## Performance budgets

- **Core Animation, not image per frame**: his loops and moves are path
  animations the system plays, so breathing and moving cost the app nothing.
  Drawing an image per frame cost about 10 ms of AppKit work a frame (see the
  decision log, Eyes). Check: CPU time over a minute with no input stays at
  zero.
- The app wakes only for the 15-second tick (with tolerance), the pointer
  while his eyes may follow it, and a move's start.
- **Pushed, not polled**: memory pressure, battery and app switches. Idle
  time, typing and CPU load have no push and are read on the tick.
