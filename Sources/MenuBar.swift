import AppKit

/// The menu bar item: Barry, and his menu with how he's doing and what you
/// can do for him.
@MainActor
final class MenuBar: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let motion = Motion()
    private let mac = Mac()
    private var pet: Pet
    private var shown = Mood.content
    private var shownMess = false
    /// A short reaction on top of his mood: playing, eating, yawning or petted.
    private var reaction: Mood?
    private var reactionEnd: Timer?
    private var yawn: Timer?
    private var tick: Timer?
    private var lastTick = Date()
    /// When the pointer came over him, while it's there.
    private var hoverStart: Date?
    private var menuOpen = false
    private var lastPointer: NSPoint?
    /// How much faster his time runs, for trying him out: 1, or 60 from the
    /// menu with Option held.
    private var speed = 1.0

    private static let saved = "pet"

    override init() {
        pet = UserDefaults.standard.data(forKey: Self.saved)
            .flatMap { try? JSONDecoder().decode(Pet.self, from: $0) } ?? Pet()
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        motion.onChange = { [weak self] in
            self?.draw()
            self?.hoverWhileMenuOpen()
        }
        mac.onChange = { [weak self] in self?.update() }
        if let button = item.button {
            motion.start(in: button)
            // Reports the pointer only while it's over him, so it costs
            // nothing the rest of the time.
            button.addTrackingArea(NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                owner: self
            ))
        }
        mac.sample()
        startTicking()
        update()
        draw()
    }

    /// Lets his time pass every 15 seconds: the needs drop and the Mac is
    /// sampled. Time the Mac spent asleep doesn't count.
    private func startTicking() {
        let timer = Timer(timeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pass() }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        tick = timer
    }

    private func pass() {
        let now = Date()
        // A gap longer than a few ticks is the Mac asleep, not time with him.
        let elapsed = min(now.timeIntervalSince(lastTick), 30)
        lastTick = now
        mac.sample()
        pet.pass(elapsed * speed, resting: pet.asleep || mac.state.away, energyRate: rhythm(at: now).energyRate)
        save()
        update()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(pet) {
            UserDefaults.standard.set(data, forKey: Self.saved)
        }
    }

    private func update() {
        let now = Date()
        let base = mood(of: pet, mac: mac.state, at: now)
        let before = (shown, shownMess)
        shown = base
        shownMess = pet.mess
        if let reaction, base != .sick, base != .asleep, reaction != .yawning || base != .dozing {
            shown = reaction
        }
        motion.stand(shown.stands)
        // Dozing, you're away: nothing to peek at, so nothing moves.
        motion.setAwake(shown != .dozing)
        motion.shy = peeks(shown)
        scheduleYawn(rhythm(at: now), mood: base)
        // Every new image costs AppKit a snapshot of the menu bar item, so
        // the tick only redraws him when his look changed.
        if before != (shown, shownMess) {
            draw()
        }
    }

    private func draw() {
        guard let button = item.button else { return }
        button.image = barry(shown, pose: motion.pose, mess: pet.mess, peeking: motion.peeking)
    }

    /// Now and then a yawn while he's tired, or as the day wears on.
    private func scheduleYawn(_ rhythm: Rhythm, mood: Mood) {
        let every = rhythm.yawnEvery ?? (mood == .tired ? 5 * 60 : nil)
        guard let every, [.tired, .content, .bored, .happy].contains(mood) else {
            yawn?.invalidate()
            yawn = nil
            return
        }
        guard yawn == nil else { return }
        let timer = Timer(timeInterval: every * .random(in: 0.7...1.3), repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.yawn = nil
                self?.react(.yawning, for: 1.6)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        yawn = timer
    }

    private func react(_ mood: Mood, for seconds: Double) {
        if mood == .playing || mood == .petted {
            motion.hop(for: seconds)
        }
        // The same reaction again, as with every pointer move while he's
        // petted, only lasts longer; nothing else about him changes.
        if mood == reaction, let reactionEnd, reactionEnd.isValid {
            reactionEnd.fireDate = Date(timeIntervalSinceNow: seconds)
            return
        }
        reaction = mood
        reactionEnd?.invalidate()
        let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.reaction = nil
                self?.update()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        reactionEnd = timer
        update()
    }

    /// Runs `change` on Barry, then saves and shows the result.
    private func care(_ change: (inout Pet, Date) -> Void) {
        change(&pet, Date())
        save()
        update()
    }

    @objc(mouseEntered:) func mouseEntered(_ event: NSEvent) {
        hoverStart = Date()
    }

    /// Moving the pointer over him for a second pets him; he keeps bobbing
    /// while it moves and stops soon after it rests or leaves.
    @objc(mouseMoved:) func mouseMoved(_ event: NSEvent) {
        petIfHovering()
    }

    private func petIfHovering() {
        guard let hoverStart, Date().timeIntervalSince(hoverStart) >= 1 else { return }
        react(.petted, for: 0.8)
    }

    /// While the menu is open it takes the pointer's events, so the tracking
    /// area hears nothing. His eyes follow the pointer then, frame by frame,
    /// so each frame checks whether it's moving over him.
    private func hoverWhileMenuOpen() {
        guard menuOpen, let frame = item.button?.window?.frame else { return }
        let pointer = NSEvent.mouseLocation
        defer { lastPointer = pointer }
        guard frame.contains(pointer) else {
            hoverStart = nil
            return
        }
        if hoverStart == nil {
            hoverStart = Date()
        }
        if let lastPointer, lastPointer != pointer {
            petIfHovering()
        }
    }

    @objc(mouseExited:) func mouseExited(_ event: NSEvent) {
        hoverStart = nil
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuOpen = true
        lastPointer = nil
        motion.watchPointer(true)
    }

    func menuDidClose(_ menu: NSMenu) {
        menuOpen = false
        motion.watchPointer(false)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for (name, value) in [("Hunger", pet.hunger), ("Fun", pet.fun), ("Energy", pet.energy), ("Clean", pet.clean)] {
            // An item without an action shows greyed out.
            menu.addItem(NSMenuItem(title: "\(name)  \(bar(value))", action: nil, keyEquivalent: ""))
        }
        if pet.sick {
            menu.addItem(NSMenuItem(title: "Barry is sick", action: nil, keyEquivalent: ""))
        }
        menu.addItem(.separator())
        if pet.sick {
            menu.addItem(button("Medicine") { $0.care { pet, now in pet.giveMedicine(at: now) } })
        }
        if pet.asleep {
            menu.addItem(button("Wake up") { $0.care { pet, _ in pet.asleep = false } })
        } else {
            if pet.wantsCoffee(at: Date()) {
                menu.addItem(button("Coffee") { $0.care { pet, now in pet.giveCoffee(at: now) } })
            }
            menu.addItem(button("Feed") { menuBar in
                menuBar.care { pet, now in pet.feed(at: now) }
                menuBar.react(.eating, for: 3)
            })
            menu.addItem(button("Play") { menuBar in
                menuBar.care { pet, now in pet.play(at: now) }
                menuBar.react(.playing, for: 3)
            })
            if pet.mess {
                menu.addItem(button("Clean up") { $0.care { pet, now in pet.cleanUp(at: now) } })
            }
            menu.addItem(button("Put to bed") { $0.care { pet, _ in pet.asleep = true } })
        }
        menu.addItem(.separator())
        if NSEvent.modifierFlags.contains(.option) {
            menu.addItem(button(speed == 1 ? "Speed up time ×60" : "Normal speed") { menuBar in
                menuBar.speed = menuBar.speed == 1 ? 60 : 1
            })
        }
        menu.addItem(button("About Menubarry") { _ in
            NSApp.activate()
            NSApp.orderFrontStandardAboutPanel()
        })
        menu.addItem(button("Quit", key: "q") { _ in NSApp.terminate(nil) })
    }

    /// A need as five blocks, filled for how well it's met.
    private func bar(_ value: Double) -> String {
        let filled = Int((value * 5).rounded(.up))
        return String(repeating: "▮", count: filled) + String(repeating: "▯", count: 5 - filled)
    }

    private func button(_ title: String, key: String = "", _ run: @escaping @MainActor (MenuBar) -> Void) -> NSMenuItem {
        let action = MenuAction { [weak self] in
            if let self { run(self) }
        }
        let item = NSMenuItem(title: title, action: #selector(MenuAction.fire), keyEquivalent: key)
        item.target = action
        // The item holds on to its action: a menu item's target is weak.
        item.representedObject = action
        return item
    }
}

@MainActor
private final class MenuAction: NSObject {
    let run: () -> Void

    init(_ run: @escaping () -> Void) {
        self.run = run
    }

    @objc func fire() {
        run()
    }
}
