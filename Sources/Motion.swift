import AppKit
import QuartzCore

/// Barry's pose: where his eyes look, how far they are closed, how far he is
/// up on his feet and how high he hops.
struct Pose: Equatable {
    /// Where the eyes look across: 0 left, 1 right, 0.5 ahead.
    var x = 0.5
    /// How far down the eyes look: 0 to 1.
    var y = 0.0
    /// How far the eyes are closed: 0 open, 1 shut.
    var lid = 0.0
    /// 0 sitting as the plain pill, 1 standing on his feet.
    var stand = 0.0
    /// How far he is off the ground mid-hop, in points; negative is up.
    var hop = 0.0
}

/// The time constant of Barry's movements: they cover 92% of a move in a
/// quarter second, the length of each half of a blink.
let ease = 0.1

/// `value` moved toward `target` for `seconds`, slowing as it nears, the same
/// at any frame rate.
func approach(_ value: Double, to target: Double, after seconds: Double) -> Double {
    value + (target - value) * (1 - exp(-seconds / ease))
}

/// Where eyes at `eyes` look toward a pointer at `pointer`, both in screen
/// points with y up. Only the direction counts, not the distance, so with the
/// menu bar at the top they mostly look down and to one side.
func following(pointer: CGPoint, eyes: CGPoint) -> (x: Double, y: Double) {
    let dx = pointer.x - eyes.x
    let dy = eyes.y - pointer.y
    let distance = (dx * dx + dy * dy).squareRoot()
    guard distance > 0 else { return (0.5, 0) }
    return (0.5 + 0.5 * dx / distance, max(dy / distance, 0))
}

/// Moves Barry. Awake, his eyes rest ahead until you move the pointer, then
/// follow it for a while, blink and come back, and wait a little before they
/// notice it again; asleep they stay put. Nothing moves while you don't. He
/// glides up on his feet and back down, and hops on request. `onChange` is
/// called on every frame he moves; between moves no frames run.
@MainActor
final class Motion: NSObject {
    var onChange: () -> Void = {}
    private(set) var pose = Pose()
    private var target = Pose()
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval?
    private var next: Timer?
    private var pointerWatch: [Any] = []
    /// Whether the eyes stay on the pointer, as they do while the menu is open.
    private var watching = false
    private var awake = true
    /// Whether his eyes are shut or happy arcs, which open only to peek at
    /// the pointer, and less often than open eyes notice it.
    var shy = false
    /// Whether shy eyes are open for a peek right now.
    private(set) var peeking = false
    private var hopStart: CFTimeInterval = 0
    private var hopEnd: CFTimeInterval?
    private weak var view: NSView?

    /// Starts Barry moving in the menu bar item `view`.
    func start(in view: NSView) {
        guard link == nil else { return }
        self.view = view
        let link = view.displayLink(target: self, selector: #selector(frame(_:)))
        link.isPaused = true
        // The common modes keep him moving while the menu is open.
        link.add(to: .main, forMode: .common)
        self.link = link
        rest()
    }

    func stand(_ on: Bool) {
        target.stand = on ? 1 : 0
        move()
    }

    /// Hops for `seconds` from now. Already hopping, he keeps going in the
    /// same rhythm.
    func hop(for seconds: Double) {
        let now = CACurrentMediaTime()
        if hopEnd.map({ now >= $0 }) ?? true {
            hopStart = now
        }
        hopEnd = now + seconds
        move()
    }

    /// Awake, the eyes notice the pointer; asleep they settle ahead and stay there.
    func setAwake(_ on: Bool) {
        guard on != awake else { return }
        awake = on
        watching = false
        peeking = false
        stopFollowing()
        next?.invalidate()
        if on {
            rest()
        } else {
            settle()
        }
    }

    /// Keeps the eyes on the pointer, blinking now and then, until called
    /// with false.
    func watchPointer(_ on: Bool) {
        guard link != nil, on != watching, awake else { return }
        watching = on
        stopFollowing()
        if on {
            if shy {
                peek()
            }
            target.lid = 0
            lookAtPointer()
            blinkLater()
        } else {
            // Shy eyes close back to their own shape with a blink.
            blink()
        }
    }

    /// Opens shy eyes from a slit, as from the middle of a blink.
    private func peek() {
        peeking = true
        pose.lid = 1
        target.lid = 0
        move()
    }

    private func settle() {
        target.x = 0.5
        target.y = 0
        target.lid = 0
        move()
    }

    private func blinkLater() {
        after(.random(in: 2...5)) { $0.blink() }
    }

    /// Settles the eyes, then after a pause waits for the pointer to move.
    /// The pause keeps him from staring at a pointer that's always moving.
    private func rest() {
        settle()
        after(shy ? .random(in: 10...20) : .random(in: 4...8)) { $0.waitForPointer() }
    }

    private func waitForPointer() {
        watchMoves { [weak self] in
            guard let self else { return }
            stopFollowing()
            if shy {
                peek()
            }
            follow()
            after(.random(in: 1.5...3)) { $0.blink() }
        }
    }

    private func blink() {
        stopFollowing()
        target.lid = 1
        move()
        after(0.25) { motion in
            // Shut, peeking eyes go back to their own shape.
            if !motion.watching {
                motion.peeking = false
            }
            motion.target.lid = 0
            motion.move()
            motion.after(0.25) { motion in
                if motion.watching {
                    motion.blinkLater()
                } else {
                    motion.rest()
                }
            }
        }
    }

    private func follow() {
        lookAtPointer()
        watchMoves { [weak self] in self?.lookAtPointer() }
    }

    /// Calls `moved` whenever the pointer moves, until `stopFollowing`.
    private func watchMoves(_ moved: @escaping @MainActor () -> Void) {
        let handler: (NSEvent) -> Void = { _ in
            MainActor.assumeIsolated { moved() }
        }
        // Reading where the pointer is needs no permission, unlike keys.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: handler) {
            pointerWatch.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { handler($0); return $0 }) {
            pointerWatch.append(local)
        }
    }

    private func stopFollowing() {
        pointerWatch.forEach(NSEvent.removeMonitor)
        pointerWatch = []
    }

    private func lookAtPointer() {
        guard let frame = view?.window?.frame else { return }
        let look = following(pointer: NSEvent.mouseLocation, eyes: CGPoint(x: frame.midX, y: frame.midY))
        target.x = look.x
        target.y = look.y
        move()
    }

    private func move() {
        link?.isPaused = false
    }

    private func after(_ seconds: Double, _ action: @escaping @MainActor (Motion) -> Void) {
        next?.invalidate()
        let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { action(self) }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        next = timer
    }

    @objc private func frame(_ link: CADisplayLink) {
        // The first frame after a pause has no previous one to measure from;
        // a long gap (a busy main thread) is capped so he doesn't jump.
        let seconds = lastFrame.map { min(link.timestamp - $0, 0.1) } ?? link.duration
        lastFrame = link.timestamp
        // An open menu takes the mouse events, so the pointer is read here.
        if watching {
            lookAtPointer()
        }
        let before = pose
        pose.x = approach(pose.x, to: target.x, after: seconds)
        pose.y = approach(pose.y, to: target.y, after: seconds)
        pose.lid = approach(pose.lid, to: target.lid, after: seconds)
        pose.stand = approach(pose.stand, to: target.stand, after: seconds)
        var hopping = false
        if let hopEnd {
            if link.timestamp < hopEnd {
                // One hop every 0.4 seconds, as high as standing leaves room
                // for under the top of the menu bar.
                pose.hop = -2 * abs(sin(.pi * (link.timestamp - hopStart) / 0.4))
                hopping = true
            } else {
                self.hopEnd = nil
                pose.hop = 0
            }
        }
        // Closer than this he has arrived and, unless the eyes watch the
        // pointer, the frames stop.
        let near = 0.0001
        if !hopping, abs(pose.x - target.x) < near, abs(pose.y - target.y) < near,
           abs(pose.lid - target.lid) < near, abs(pose.stand - target.stand) < near {
            pose = target
            if !watching {
                link.isPaused = true
                lastFrame = nil
            }
        }
        if pose != before {
            onChange()
        }
    }
}
