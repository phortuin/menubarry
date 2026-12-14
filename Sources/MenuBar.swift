import AppKit

/// The menu bar item: Barry living his day. A click on him, or the pointer
/// moving over him, bothers him; right-click or Control-click opens his menu.
@MainActor
final class MenuBar: NSObject {
    /// As wide as his widest pose, so the icons beside him never shift.
    private let item = NSStatusBar.system.statusItem(withLength: 36)
    private let view: BarryView
    private let gaze: Gaze
    private let mac = Mac()
    private var life = Life(at: Date())
    private var tick: Timer?
    /// How much faster than real time his day runs: 1, or faster from the
    /// debug menu so his rhythm can be watched without waiting.
    private var speed = 1.0
    /// Where his day's clock was, in real time and in his time, when the
    /// speed last changed.
    private var clockSet = (real: Date(), day: Date())
    /// When the pointer came over him, while it's there.
    private var hoverStart: Date?
    private var hoverWait: Timer?
    /// Clicks while he's still reacting to you, since the reaction began.
    private var clicksInReaction = 0

    override init() {
        // A status item made with a length always has a button.
        let button = item.button!
        view = BarryView(frame: button.bounds)
        gaze = Gaze(view: view)
        super.init()
        view.autoresizingMask = [.width, .height]
        button.addSubview(view)
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        // Reports the pointer only while it's over him, so it costs nothing
        // the rest of the time.
        button.addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self
        ))
        gaze.onLook = { [weak self] in self?.view.look($0) }
        gaze.onBlink = { [weak self] in self?.view.blink() }
        view.onSettled = { [weak self] in
            // A reaction is over; the next one counts its clicks afresh.
            self?.clicksInReaction = 0
            self?.updateGaze()
        }
        mac.onChange = { [weak self] in self?.pass() }
        mac.onAppSwitch = { [weak self] in
            self?.act { $0.appSwitched(dice: dice) }
        }
        mac.sample()
        startTicking()
        view.settle(in: life.loop)
        // Hello: the combo when he starts.
        view.play([.combo])
        updateGaze()
    }

    /// The time in his day: real time, unless the debug menu speeds it up.
    private func now() -> Date {
        clockSet.day.addingTimeInterval(Date().timeIntervalSince(clockSet.real) * speed)
    }

    /// Lets his day go on every 15 seconds of his time: the Mac is sampled
    /// and he may change loop or do something.
    private func startTicking() {
        tick?.invalidate()
        let timer = Timer(timeInterval: 15 / speed, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pass() }
        }
        timer.tolerance = 5 / speed
        RunLoop.main.add(timer, forMode: .common)
        tick = timer
    }

    private func pass() {
        let typingResumed = mac.sample()
        act { life in
            var moves = life.tick(at: now(), mac: mac.state, dice: dice)
            if typingResumed {
                moves += life.typingResumed(dice: dice)
            }
            return moves
        }
    }

    /// Runs `change` on his day, then shows the moves it returns and the loop
    /// he ends up in.
    private func act(_ change: (inout Life) -> [Move]) {
        let moves = change(&life)
        view.settle(in: life.loop)
        if !moves.isEmpty {
            view.play(moves)
        }
        updateGaze()
    }

    private func updateGaze() {
        gaze.lively = life.isLively(at: now())
        gaze.enable(life.loop.watches && !view.isMoving)
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            item.menu = menu(debug: NSEvent.modifierFlags.contains(.option))
            item.button?.performClick(nil)
            item.menu = nil
        } else if view.current?.isReaction == true {
            clicksInReaction += 1
            view.interrupt(with: life.clickWhileReacting(at: now(), count: clicksInReaction, dice: dice))
            updateGaze()
        } else if view.current == .oneEye {
            let moves = life.clickWhileOneEyeOpen(at: now(), dice: dice)
            view.settle(in: life.loop)
            view.interrupt(with: moves)
            updateGaze()
        } else {
            act { $0.click(at: now(), dice: dice) }
        }
    }

    /// The pointer on him for 5 seconds, resting or moving, bothers him: he
    /// rolls his eyes and giggles, and again each time that ends while the
    /// pointer keeps moving over him.
    @objc(mouseEntered:) func mouseEntered(_ event: NSEvent) {
        hoverStart = Date()
        hoverWait?.invalidate()
        let timer = Timer(timeInterval: Self.hoverDelay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.hovered() }
        }
        RunLoop.main.add(timer, forMode: .common)
        hoverWait = timer
    }

    @objc(mouseMoved:) func mouseMoved(_ event: NSEvent) {
        hovered()
    }

    @objc(mouseExited:) func mouseExited(_ event: NSEvent) {
        hoverStart = nil
        hoverWait?.invalidate()
    }

    private func hovered() {
        // A little early is fine: the timer may fire a hair before its time.
        guard let hoverStart, Date().timeIntervalSince(hoverStart) >= Self.hoverDelay - 0.1, !view.isMoving else { return }
        act { $0.hover(at: now(), dice: dice) }
    }

    private static let hoverDelay: TimeInterval = 5

    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel()
    }

    // MARK: - Menu

    /// His menu: About and Quit. Opened with Option held, it also shows
    /// what's next in his day, lets you play any move or put him in any
    /// loop, and speeds up his day, for watching and tuning him.
    private func menu(debug: Bool) -> NSMenu {
        let menu = NSMenu()
        if debug {
            for line in upcoming() {
                menu.addItem(NSMenuItem(title: line, action: nil, keyEquivalent: ""))
            }
            menu.addItem(.separator())
            menu.addItem(submenu("Play", Move.allCases.map { ($0.title, $0.rawValue) }, #selector(playMove)))
            menu.addItem(submenu("Put Him In", Loop.allCases.map { ($0.title, $0.rawValue) }, #selector(enterLoop)))
            let fast = NSMenuItem(title: "Speed Up His Day ×10", action: #selector(toggleSpeed), keyEquivalent: "")
            fast.target = self
            fast.state = speed > 1 ? .on : .off
            menu.addItem(fast)
            menu.addItem(.separator())
        }
        let about = NSMenuItem(title: "About Menubarry", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return menu
    }

    private func submenu(_ title: String, _ entries: [(String, String)], _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu()
        for (name, value) in entries {
            let entry = NSMenuItem(title: name, action: action, keyEquivalent: "")
            entry.target = self
            entry.representedObject = value
            menu.addItem(entry)
        }
        item.submenu = menu
        return item
    }

    /// What's next in his day, in real time: the loop he's in and when it
    /// ends, his next move and his next shaping.
    private func upcoming() -> [String] {
        let at = now()
        func countdown(_ date: Date) -> String {
            let seconds = Int((date.timeIntervalSince(at) / speed).rounded())
            return seconds <= 0 ? "due" : "in \(seconds / 60):" + String(format: "%02d", seconds % 60)
        }
        var lines = [life.loopEnds == .distantFuture
            ? "\(life.loop.title) while you're away"
            : "\(life.loop.title), ends \(countdown(life.loopEnds))"]
        if life.isLively(at: at), let until = life.livelyUntil {
            lines.append("Lively, ends \(countdown(until))")
        }
        lines.append("Next move \(countdown(life.nextMove))")
        lines.append("Next shaping \(countdown(life.nextShaping))")
        return lines
    }

    @objc private func playMove(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let move = Move(rawValue: raw) else { return }
        view.interrupt(with: [move])
        updateGaze()
    }

    @objc private func enterLoop(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let loop = Loop(rawValue: raw) else { return }
        act { life in
            life.enter(loop, at: now(), dice: dice)
            return []
        }
    }

    @objc private func toggleSpeed() {
        clockSet = (real: Date(), day: now())
        speed = speed > 1 ? 1 : 10
        startTicking()
    }
}

/// Names from the vocabulary, for the debug menu.
private extension Move {
    var title: String {
        switch self {
        case .wake: "Waking Up"
        case .fallAsleep: "Falling Asleep"
        case .oneEye: "One Eye Open"
        case .rollOver: "Rolling Over"
        case .rollBack: "Rolling Back"
        case .glanceLeft: "Glance Left"
        case .glanceRight: "Glance Right"
        case .perk: "Perking Up"
        case .jump: "Jump"
        case .backflip: "Backflip"
        case .yawn: "Yawn"
        case .bothered: "Bothered"
        case .shake: "Brrrr"
        case .combo: "The Combo"
        case .shaping: "Shaping"
        }
    }
}

private extension Loop {
    var title: String {
        switch self {
        case .asleep: "Asleep"
        case .back: "On His Back"
        case .resting: "Resting"
        case .awake: "Awake"
        case .flustered: "Flustered"
        case .droopy: "Droopy"
        }
    }
}

/// A roll of the die, from 0 up to 1.
private func dice() -> Double {
    .random(in: 0..<1)
}
