import AppKit

/// Where eyes at `eyes` look toward a pointer at `pointer`, both in screen
/// points with y up, as an offset for his eyes in points (y down). Only the
/// direction counts, not the distance, so with the menu bar at the top they
/// mostly look down and to one side.
func gaze(toward pointer: CGPoint, from eyes: CGPoint) -> CGVector {
    let dx = pointer.x - eyes.x
    let dy = eyes.y - pointer.y
    let distance = (dx * dx + dy * dy).squareRoot()
    guard distance > 0 else { return .zero }
    return CGVector(dx: 4.5 * dx / distance, dy: 2.2 * max(dy / distance, 0))
}

/// When Barry's eyes follow the pointer. They rest until it moves, follow it
/// for a while, blink, and wait before they notice it again; when he's lively
/// they follow longer and wait less. Nothing runs while the pointer is
/// still: the pointer is only watched while his eyes are free to follow it.
@MainActor
final class Gaze {
    var onLook: (CGVector) -> Void = { _ in }
    var onBlink: () -> Void = {}
    var lively = false
    private var enabled = false
    private var monitors: [Any] = []
    private var next: Timer?
    private weak var view: NSView?

    init(view: NSView) {
        self.view = view
    }

    /// Lets his eyes follow the pointer, or stops them.
    func enable(_ on: Bool) {
        guard on != enabled else { return }
        enabled = on
        stopWatching()
        next?.invalidate()
        if on {
            rest()
        }
    }

    private func rest() {
        after(lively ? .random(in: 0.5...1.5) : .random(in: 4...8)) { $0.waitForPointer() }
    }

    private func waitForPointer() {
        watch { gaze in
            gaze.stopWatching()
            gaze.follow()
            gaze.after(gaze.lively ? .random(in: 4...8) : .random(in: 1.5...3)) { gaze in
                gaze.stopWatching()
                gaze.onBlink()
                gaze.onLook(.zero)
                gaze.rest()
            }
        }
    }

    private func follow() {
        lookAtPointer()
        watch { $0.lookAtPointer() }
    }

    private func lookAtPointer() {
        guard let frame = view?.window?.frame else { return }
        onLook(gaze(toward: NSEvent.mouseLocation, from: CGPoint(x: frame.midX, y: frame.midY)))
    }

    /// Calls `moved` whenever the pointer moves, until `stopWatching`.
    private func watch(_ moved: @escaping @MainActor (Gaze) -> Void) {
        let handler: (NSEvent) -> Void = { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { moved(self) }
            }
        }
        // Reading where the pointer is needs no permission, unlike keys.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: handler) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { handler($0); return $0 }) {
            monitors.append(local)
        }
    }

    private func stopWatching() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
    }

    private func after(_ seconds: Double, _ action: @escaping @MainActor (Gaze) -> Void) {
        next?.invalidate()
        let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { action(self) }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        next = timer
    }
}
