import AppKit

/// Barry in the menu bar: a jelly body with his eyes cut out of it, drawn in
/// the menu bar's own text colour. Core Animation plays his moves and loops,
/// so the app does no work while he breathes or moves.
@MainActor
final class BarryView: NSView {
    private let body = CAShapeLayer()
    private let mask = CAShapeLayer()
    private(set) var loop = Loop.awake
    private var queue: [Move] = []
    private(set) var isMoving = false
    /// The move playing now, if any.
    private(set) var current: Move?
    /// Counts the moves started, so a move cut off by another doesn't end
    /// the new one when Core Animation reports it finished.
    private var started = 0
    private var gaze = CGVector.zero
    /// Called when a move ends and he's back in his loop.
    var onSettled: () -> Void = {}

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        // Paths are drawn with y down. A mask lies in the space of the layer
        // it masks, so flipping the body flips the mask too; flipping the
        // mask as well would mirror his eyes up off his face.
        body.isGeometryFlipped = true
        body.fillRule = .evenOdd
        mask.fillRule = .evenOdd
        mask.fillColor = NSColor.black.cgColor
        body.mask = mask
        layer?.addSublayer(body)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError()
    }

    override func layout() {
        super.layout()
        // His item is 22 points tall, the menu bar usually more. He spans the
        // bar's whole height, so at rest he sits in its middle and his tall
        // moves can rise above the item.
        var frame = bounds
        if let window {
            let inWindow = convert(bounds, to: nil)
            frame = CGRect(x: 0, y: -inWindow.minY, width: bounds.width, height: window.frame.height)
        }
        guard body.frame != frame else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body.frame = frame
        mask.frame = body.bounds
        CATransaction.commit()
        // Moves asked for before he had a size, like his hello, play now.
        if !isMoving {
            if queue.isEmpty {
                startLoop()
            } else {
                next()
            }
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        effectiveAppearance.performAsCurrentDrawingAppearance {
            body.fillColor = NSColor.labelColor.cgColor
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        viewDidChangeEffectiveAppearance()
        // Nothing between him and the menu bar may cut off what he draws
        // above or below his item.
        var view: NSView? = self
        while let current = view {
            current.wantsLayer = true
            current.layer?.masksToBounds = false
            view = current.superview
        }
        // A bar of another height, on another screen, means another fit.
        NotificationCenter.default.removeObserver(self)
        if let window {
            for name in [NSWindow.didChangeScreenNotification, NSWindow.didResizeNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(windowChanged), name: name, object: window)
            }
        }
        needsLayout = true
    }

    @objc private func windowChanged() {
        needsLayout = true
    }

    /// Plays `moves` after any still waiting, then his loop.
    func play(_ moves: [Move]) {
        queue += moves
        if !isMoving {
            next()
        }
    }

    /// Cuts the move playing now short and plays `moves` instead.
    func interrupt(with moves: [Move]) {
        queue = moves
        next()
    }

    /// Changes his loop; it starts once his moves are done.
    func settle(in loop: Loop) {
        guard loop != self.loop else { return }
        self.loop = loop
        if !isMoving {
            startLoop()
        }
    }

    /// Moves his eyes toward `gaze`, in points, if his loop lets him watch.
    func look(_ gaze: CGVector) {
        self.gaze = gaze
        guard !isMoving, loop.watches, body.bounds.height > 0 else { return }
        let target = shapes(at(loop.script, 0), gaze: gaze, in: body.bounds.size).mask
        animate(mask, to: target, over: 0.25)
    }

    /// A quick blink while he's awake.
    func blink() {
        guard !isMoving, loop == .awake, body.bounds.height > 0 else { return }
        var frame = at(loop.script, 0)
        let open = shapes(frame, gaze: gaze, in: body.bounds.size).mask
        frame.left = .relax
        frame.right = .relax
        let shut = shapes(frame, gaze: gaze, in: body.bounds.size).mask
        let blink = CAKeyframeAnimation(keyPath: "path")
        blink.values = [open, shut, shut, open]
        blink.keyTimes = [0, 0.3, 0.6, 1]
        blink.calculationMode = .discrete
        blink.duration = 0.35
        mask.add(blink, forKey: "blink")
    }

    private func next() {
        guard body.bounds.height > 0, !queue.isEmpty else {
            isMoving = false
            current = nil
            startLoop()
            onSettled()
            return
        }
        isMoving = true
        gaze = .zero
        let move = queue.removeFirst()
        current = move
        started += 1
        let mine = started
        superview?.setAccessibilityLabel("Barry, \(move.rawValue)")
        // Built once per play: shaping rolls a new shape each time.
        let script = move.script
        let frames = shapes(script, in: body.bounds.size)
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.started == mine else { return }
                self.next()
            }
        }
        run(frames, duration: script.duration, repeating: false)
        CATransaction.commit()
    }

    private func startLoop() {
        guard body.bounds.height > 0 else { return }
        superview?.setAccessibilityLabel("Barry, \(loop.rawValue)")
        let script = loop.script
        // Only the outline breathes in most loops; then the eyes stay put,
        // free to follow the pointer.
        let eyesMove = script.frames.contains { $0.left != script.frames[0].left || $0.look != script.frames[0].look || $0.turn != 0 }
        let frames = shapes(script, rate: 15, gaze: loop.watches ? gaze : .zero, in: body.bounds.size)
        run(frames, duration: script.duration, repeating: true, eyes: eyesMove)
    }

    /// Plays `frames` evenly over `duration` on his body, and on his eyes too
    /// unless `eyes` is false, when they take the first frame's.
    private func run(_ frames: [Shapes], duration: Double, repeating: Bool, eyes: Bool = true) {
        body.removeAllAnimations()
        mask.removeAllAnimations()
        // Core Animation's own quarter-second blend would mix eyes of
        // different shapes, which it can't; only these animations move him.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body.path = frames.last?.body
        mask.path = eyes ? frames.last?.mask : frames.first?.mask
        CATransaction.commit()
        body.add(keyframes(frames.map(\.body), duration, repeating, .linear), forKey: "move")
        if eyes {
            // Eyes change shape (round to ^^), and Core Animation can only
            // blend paths built alike, so the eyes step from frame to frame.
            mask.add(keyframes(frames.map(\.mask), duration, repeating, .discrete), forKey: "move")
        }
    }

    private func keyframes(_ paths: [CGPath], _ duration: Double, _ repeating: Bool, _ mode: CAAnimationCalculationMode) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: "path")
        animation.values = paths
        animation.duration = duration
        animation.calculationMode = mode
        animation.repeatCount = repeating ? .infinity : 1
        return animation
    }

    private func animate(_ layer: CAShapeLayer, to path: CGPath, over seconds: Double) {
        // From the eyes as set, not as shown: mid-blink they're another shape.
        let glide = CABasicAnimation(keyPath: "path")
        glide.fromValue = layer.path
        glide.toValue = path
        glide.duration = seconds
        glide.timingFunction = CAMediaTimingFunction(name: .easeOut)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.path = path
        CATransaction.commit()
        layer.add(glide, forKey: "look")
    }
}
