# Menubarry

> Barry, a tamagotchi that lives in the menu bar

- Has needs (Hunger, Fun, Energy, Clean) that drop while you use the Mac; Feed, Play, Clean up and Put to bed from his menu
- Wants his coffee in the morning, dips after lunch and gets tired as the day goes on
- Gets sick when neglected and better with Medicine; never dies
- Dozes when you're away, sweats when the Mac is busy, droops when the battery is low
- Sits as a plain pill and gets up on his feet when he's lively
- Follows the pointer with his eyes, and bobs happily when you move it over him
- Works with dark/light color scheme, and costs no CPU while you're not using the Mac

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

Hold Option while opening Barry's menu for **Speed up time ×60**, to see his needs run down within minutes.

## License

[MIT](license)
