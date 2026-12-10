# Menubarry

> Barry, a little jelly creature who lives in the menu bar

- Goes about his day by himself: sleeps (sometimes on his back), rests, looks around, perks up, jumps, does a backflip, yawns
- Follows the pointer with his eyes now and then
- Click him, or move the pointer over him, and he wakes up, jumps or wiggles happily, and stays lively for a while
- Notices the Mac: dozes off when you're away and wakes when you're back, gets flustered when it's busy, droops on low battery, glances when you switch apps or start typing
- Livelier in the morning, sleepier in the evening
- Right-click for the menu
- Works with dark/light color scheme, and costs no CPU while he breathes and moves

A cousin of the little dude in [MenubarTimer](https://github.com/phortuin/menubar-timer). Built with [Claude Code](https://claude.com/claude-code).

## Build

A native AppKit app for macOS 27. The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
$ brew install xcodegen
$ xcodegen
$ xcodebuild -scheme Menubarry -configuration Release -derivedDataPath build
$ cp -R build/Build/Products/Release/Menubarry.app /Applications/
```

Run the tests with `xcodebuild test -scheme Menubarry -derivedDataPath build/tests`.

## Todo

- [ ] Rolling over (from on his back to his normal sleep): the turn looks wrong
- [ ] On his back: his eyes are too small
- [ ] Rolling his eyes on hover: the movement is off
- [ ] Check how he looks on an external, non-Retina screen with a shorter menu bar
- [ ] An app icon of Barry

## License

[MIT](license)
