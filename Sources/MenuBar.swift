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
    private let menu = NSMenu()
    private var tick: Timer?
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
        let about = NSMenuItem(title: "About Menubarry", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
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

    /// Lets his day go on every 15 seconds: the Mac is sampled and he may
    /// change loop or do something.
    private func startTicking() {
        let timer = Timer(timeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pass() }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        tick = timer
    }

    private func pass() {
        let typingResumed = mac.sample()
        act { life in
            var moves = life.tick(at: Date(), mac: mac.state, dice: dice)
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
        gaze.lively = life.isLively(at: Date())
        gaze.enable(life.loop.watches && !view.isMoving)
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            item.menu = menu
            item.button?.performClick(nil)
            item.menu = nil
        } else if view.current?.isReaction == true {
            clicksInReaction += 1
            view.interrupt(with: life.clickWhileReacting(at: Date(), count: clicksInReaction, dice: dice))
            updateGaze()
        } else {
            act { $0.click(at: Date(), dice: dice) }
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
        act { $0.hover(at: Date(), dice: dice) }
    }

    private static let hoverDelay: TimeInterval = 5

    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel()
    }
}

/// A roll of the die, from 0 up to 1.
private func dice() -> Double {
    .random(in: 0..<1)
}
