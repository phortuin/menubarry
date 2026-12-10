# Menubarry: project notes

A tamagotchi in the macOS menu bar: Barry, a cousin of the little dude in
`../menubar-timer`. An AppKit status item and menu, no Dock icon, macOS 27.
Built from `project.yml` with XcodeGen; the `.xcodeproj` is generated and not
in git. Signed to run locally (no Apple ID).

## Vocabulary

- **Barry**: the pet in the menu bar. The app is **Menubarry**.
- **Needs**: **Hunger**, **Fun**, **Energy**, **Clean**, each from full to
  empty, shown as five blocks at the top of the menu (full blocks: well met).
  Menu items that fill them: **Feed**, **Play**, **Put to bed** / **Wake
  up**, **Clean up**, and **Coffee** from 9:00 until noon, until he's had it.
- **Mess**: the pile beside him once Clean is low; Clean up removes it.
- **Sick**: after a need has been empty for a while of use; only
  **Medicine** cures it. He never dies.
- **Asleep**: put to bed; Energy refills, he wakes when it's full.
  **Dozing**: you've been away from the Mac for a while.
- **Daily rhythm**: a dip after lunch, tired after 16:00, properly tired
  after 20:00 (and through the night): Energy drops faster, he yawns.
- **Moods**: content, happy, wants coffee, hungry, bored, tired, yawning,
  dirty, sick, asleep, dozing, drained (low battery), busy (high CPU or
  critical memory pressure), playing, eating, petted. One shows at a time, by weight
  (`mood(of:)`); playing, eating, yawning and petted are short reactions on
  top.
- **Petting**: moving the pointer over him for a second; he stands and bobs
  with happy eyes while it keeps moving.
- **Sitting / standing**: he sits as the plain pill and gets up on his feet
  for the lively moods (`Mood.stands`).
- **Eyes**: rest ahead until you move the pointer, then follow it for a
  while, blink and settle, and pause before noticing it again; on the
  pointer while the menu is open. They never move on their own. Shut or
  happy eyes (^^) **peek**: now and then they open from a slit to look at
  the pointer, then blink back. Dozing, they stay shut.

## Rules

- Needs drop only while you use the Mac. Time the Mac sleeps doesn't
  count, so he doesn't wake up starving or sick every morning.
- Barry is one template image (one colour, eyes and mouth cut out) so macOS
  turns him black or white with the menu bar. Keep it that way.
- The design lives in Claude Design: moods, behaviours, rules and menu at
  https://claude.ai/artifact/HB67zpZN9ad5fbrFqiJEQW; its Barry component
  mirrors `Drawing.swift` (points, y down). The first body exploration is
  at https://claude.ai/artifact/NEqEa31QpbnLR64sTuXhfe.
- Barry evolving is planned for later.

## Build

Every build is a Release build; regenerate the project first. To build and
install:

```bash
xcodegen
xcodebuild -scheme Menubarry -configuration Release -derivedDataPath build
cp -R build/Build/Products/Release/Menubarry.app /Applications/
```

Tests: `xcodebuild test -scheme Menubarry -derivedDataPath build/tests`.
They compile `Needs.swift` in, so a run doesn't launch the app.

The Option key held while opening the menu shows **Speed up time ×60**, for
trying him out.

## Code

- `Needs.swift`: the pure part, tested: `Pet` (needs, sick, asleep, care
  actions), `rhythm`, `MacState` and `mood(of:)`.
- `Motion.swift`: eyes, getting up and hopping; frames only while he moves.
- `Drawing.swift`: Barry per mood as a template image.
- `Mac.swift`: idle, CPU load, memory pressure, battery.
- `MenuBar.swift`: status item, menu, the 15-second tick, saving `Pet` in
  `UserDefaults`.

## Performance budgets

- **Idle CPU ~0%**: one timer every 15 s (with tolerance) samples the Mac
  and lets time pass; frames run only while he moves. Check: Activity
  Monitor over a few minutes with no input.
- **Pushed, not polled**: memory pressure (dispatch source) and battery
  (IOKit notification). Idle time and CPU load have no push and are read on
  the tick.
- **One frame under 1 ms** to build Barry's image.
- Every new image costs AppKit a snapshot of the menu bar item, far more than
  drawing it: redraw only when something changed, and never animate while
  nobody is at the Mac. Tried and dropped: eyes wandering on their own, a
  30 fps cap (see the decision log, Eyes).
