import AppKit

/// One of Barry's outlines: 16 points clockwise from the middle of the
/// ground, in points, with y down and the ground at 0, so up is negative.
/// Every outline has the same 16 points, so one can flow into the next.
typealias Outline = [CGPoint]

enum Eye: Equatable {
    case round, relax, happy, closed, squeeze, wide, back
    /// Shuddering: big, bold > <.
    case cringe
    /// Tired but awake: the round eye with a flat lid across its top half.
    case lidded
}

/// A key pose in a move or loop: his outline, his eyes (left, right), where
/// they look, how far he's lifted, how far he's turned (degrees clockwise),
/// how far his face has rolled over his back (0 to 1, see `faceRoll`), and
/// whether his yawning mouth and his sweat drop show.
struct Frame {
    var outline: Outline
    var left: Eye
    var right: Eye
    var look = CGVector.zero
    var up = 0.0
    var turn = 0.0
    var roll = 0.0
    /// Moves each eye on its own, mirrored: the left eye by this, the right
    /// one by its mirror image, so they can go round in opposite directions.
    var mirrored = CGVector.zero
    /// How far each eye sits from the middle of his face.
    var spacing = 3.8
    var mouth = false
    var drop = false

    init(_ outline: Outline, _ eyes: Eye, look: CGVector = .zero, up: Double = 0, turn: Double = 0, roll: Double = 0, mouth: Bool = false, drop: Bool = false) {
        self.init(outline, eyes, eyes, look: look, up: up, turn: turn, roll: roll, mouth: mouth, drop: drop)
    }

    init(_ outline: Outline, _ left: Eye, _ right: Eye, look: CGVector = .zero, up: Double = 0, turn: Double = 0, roll: Double = 0, mouth: Bool = false, drop: Bool = false) {
        self.outline = outline
        self.left = left
        self.right = right
        self.look = look
        self.up = up
        self.turn = turn
        self.roll = roll
        self.mouth = mouth
        self.drop = drop
    }
}

/// How far his face moves up for `roll`, in points: over the first half it
/// slides up and off his top edge, over the second it comes back in from
/// below, so at 1 it's back in place, as if he went over backwards. Holes
/// are only cut where they overlap him, so off his edge his face is gone.
private func faceRoll(_ roll: Double) -> Double {
    let travel = 12.0
    return roll < 0.5 ? -2 * roll * travel : 2 * (1 - roll) * travel
}

/// Key poses at key times (0 to 1) over `duration` seconds, with an easing
/// for each step between them.
struct Script {
    var duration: Double
    var frames: [Frame]
    var times: [Double]
    var easings: [Easing]

    init(_ duration: Double, _ frames: [Frame], _ times: [Double], easings: [Easing]? = nil) {
        self.duration = duration
        self.frames = frames
        self.times = times
        self.easings = easings ?? Array(repeating: .inOut, count: frames.count - 1)
    }

    /// The same poses played backwards.
    var reversed: Script {
        Script(duration, frames.reversed(), times.reversed().map { 1 - $0 }, easings: easings.reversed())
    }
}

/// A cubic timing curve from (0, 0) to (1, 1), as in CSS.
struct Easing {
    var x1, y1, x2, y2: Double

    static let inOut = Easing(x1: 0.42, y1: 0, x2: 0.58, y2: 1)
    /// Quick to start: a take-off.
    static let out = Easing(x1: 0.2, y1: 0.8, x2: 0.4, y2: 1)
    /// Speeding up: a fall.
    static let gravity = Easing(x1: 0.6, y1: 0, x2: 0.9, y2: 0.6)
    /// Even: for waves, which shouldn't pause between poses.
    static let linear = Easing(x1: 0, y1: 0, x2: 1, y2: 1)

    func callAsFunction(_ x: Double) -> Double {
        func bezier(_ t: Double, _ a: Double, _ b: Double) -> Double {
            3 * (1 - t) * (1 - t) * t * a + 3 * (1 - t) * t * t * b + t * t * t
        }
        var low = 0.0, high = 1.0
        for _ in 0..<20 {
            let mid = (low + high) / 2
            if bezier(mid, x1, x2) < x {
                low = mid
            } else {
                high = mid
            }
        }
        return bezier((low + high) / 2, y1, y2)
    }
}

// MARK: - Outlines

private func outline(_ points: [(Double, Double)]) -> Outline {
    points.map { CGPoint(x: $0.0, y: $0.1) }
}

private func scaled(_ shape: Outline, _ sx: Double, _ sy: Double) -> Outline {
    shape.map { CGPoint(x: $0.x * sx, y: $0.y * sy) }
}

/// Tilted sideways, as a share of his height: positive leans right.
private func leaning(_ shape: Outline, _ k: Double) -> Outline {
    shape.map { CGPoint(x: $0.x - $0.y * k, y: $0.y) }
}

/// The lump: Barry at rest, low and a little lumpy, from the sketch.
private let lump = outline([(0, 0.3), (6, 0.1), (11, -0.4), (13.8, -2.5), (14.2, -6), (13, -9.4), (9, -10.8), (4, -11.2), (-1, -11.5), (-6, -11.3), (-10.5, -10.6), (-13.6, -8.6), (-14.4, -5), (-13.2, -1.6), (-10, 0), (-5, 0.4)])
/// On his back: lopsided, most of him bulging up on the left.
private let heavyLeft = outline([(0, 0.3), (6, 0.2), (11, -0.2), (13.6, -1.8), (14, -4.2), (12.4, -6.6), (8.6, -8), (3.8, -9.4), (-1, -11.4), (-5.6, -12.8), (-10.2, -12.6), (-13.4, -10.4), (-14.6, -6.6), (-13.6, -2.6), (-10.4, -0.2), (-5, 0.4)])
/// The mirror, taken point by point the other way round so the outline keeps
/// running clockwise and one side flows into the other.
private let heavyRight = heavyLeft.indices.map { i in
    let p = heavyLeft[(16 - i) % 16]
    return CGPoint(x: -p.x, y: p.y)
}

/// Perked up: the lump stretched up like a pear, his weight staying low:
/// wide at the bottom, narrowing toward the top.
private let tall = lump.map { p in
    let y = p.y * 1.66
    return CGPoint(x: p.x * (0.74 - 0.26 * max(0, -y) / 19), y: y)
}
private let breathing = scaled(lump, 1.02, 0.94)
private let squash = scaled(lump, 1.12, 0.8)
private let long = scaled(lump, 1.22, 0.72)
private let yawnUp = scaled(lump, 0.86, 1.28)
private let hopUp = scaled(lump, 0.9, 1.15)
private let crouch = scaled(lump, 1.18, 0.7)
private let launch = scaled(lump, 0.82, 1.3)
private let apex = scaled(lump, 0.95, 1.05)
private let falling = scaled(lump, 0.85, 1.2)
// As wide as his item lets him: 36 points.
private let landed = scaled(lump, 1.22, 0.62)
private let rebound = scaled(lump, 0.92, 1.1)
private let settled = scaled(lump, 1.04, 0.96)
private let overshoot = tall.map { CGPoint(x: $0.x * ($0.y < -3 ? 0.9 : 1), y: $0.y * 1.08) }
/// Sad: spread out flat, the top sagging in the middle.
private let puddle = lump.map { p in
    CGPoint(x: p.x * 1.16, y: p.y * 0.72 + (abs(p.x) < 8 ? 0.8 * (1 - abs(p.x) / 8) : 0))
}
private let droopyLook = CGVector(dx: 0, dy: 0.6)
/// Turning over he narrows a little, so on his end he fits under the top of
/// the menu bar.
private let turning = scaled(lump, 0.78, 1.05)
/// The lump upside down around its middle, the points starting from its top
/// so this one also starts at the middle of the ground.
private let flipped = lump.indices.map { i in
    let p = lump[(i + 8) % 16]
    return CGPoint(x: -p.x, y: -11.5 - p.y)
}

/// Where turns go round: his middle.
private let turnCentre = -5.75

// MARK: - Loops and moves

extension Loop {
    var script: Script {
        switch self {
        case .asleep:
            Script(4, [Frame(lump, .closed), Frame(breathing, .closed), Frame(lump, .closed)], [0, 0.5, 1])
        case .back:
            Script(30, [
                Frame(heavyLeft, .back, look: CGVector(dx: -3, dy: 0)),
                Frame(scaled(heavyLeft, 1.02, 0.95), .back, look: CGVector(dx: -3, dy: 0)),
                Frame(heavyLeft, .back, look: CGVector(dx: -3, dy: 0)),
                Frame(heavyRight, .back, look: CGVector(dx: 3, dy: 0)),
                Frame(scaled(heavyRight, 1.02, 0.95), .back, look: CGVector(dx: 3, dy: 0)),
                Frame(heavyRight, .back, look: CGVector(dx: 3, dy: 0)),
                Frame(heavyLeft, .back, look: CGVector(dx: -3, dy: 0)),
            ], [0, 0.2, 0.4, 0.5, 0.7, 0.9, 1])
        case .resting:
            Script(3.4, [Frame(lump, .relax), Frame(breathing, .relax), Frame(lump, .relax)], [0, 0.5, 1])
        case .awake:
            Script(3.4, [Frame(lump, .round), Frame(breathing, .round), Frame(lump, .round)], [0, 0.5, 1])
        case .flustered:
            Script(1.2, [
                Frame(lump, .wide, drop: true), Frame(leaning(lump, 0.07), .wide, drop: true),
                Frame(leaning(lump, -0.07), .wide, drop: true), Frame(leaning(lump, 0.05), .wide, drop: true),
                Frame(lump, .wide, drop: true),
            ], [0, 0.2, 0.45, 0.7, 1])
        case .droopy:
            Script(6, [
                Frame(puddle, .lidded, look: droopyLook), Frame(scaled(puddle, 1.02, 0.94), .lidded, look: droopyLook),
                Frame(puddle, .lidded, look: droopyLook), Frame(puddle, .closed, look: droopyLook),
                Frame(puddle, .lidded, look: droopyLook), Frame(scaled(puddle, 1.02, 0.94), .lidded, look: droopyLook),
                Frame(puddle, .lidded, look: droopyLook),
            ], [0, 0.25, 0.5, 0.56, 0.62, 0.81, 1])
        }
    }

    /// Whether his eyes may follow the pointer in this loop.
    var watches: Bool {
        self == .awake || self == .resting
    }
}

extension Move {
    var script: Script {
        switch self {
        case .wake:
            // A stretch and a yawn, then groggy: heavy eyes, nodding off for
            // a moment, a slow blink, and only then awake, with a little shake.
            Script(7, [
                Frame(lump, .closed), Frame(lump, .closed), Frame(long, .squeeze), Frame(long, .squeeze),
                Frame(yawnUp, .squeeze, mouth: true), Frame(yawnUp, .squeeze, mouth: true),
                Frame(breathing, .relax), Frame(lump, .closed), Frame(lump, .relax), Frame(lump, .closed),
                Frame(lump, .round), Frame(leaning(lump, 0.05), .round), Frame(leaning(lump, -0.04), .round), Frame(lump, .round),
            ], [0, 0.08, 0.18, 0.27, 0.36, 0.45, 0.54, 0.62, 0.7, 0.77, 0.83, 0.88, 0.93, 1])
        case .fallAsleep:
            Script(3, [
                Frame(lump, .round), Frame(yawnUp, .squeeze, mouth: true), Frame(yawnUp, .squeeze, mouth: true),
                Frame(lump, .relax), Frame(lump, .closed),
            ], [0, 0.2, 0.5, 0.75, 1])
        case .oneEye:
            Script(4, [
                Frame(lump, .closed), Frame(lump, .closed), Frame(lump, .closed, .round),
                Frame(lump, .closed, .round, look: CGVector(dx: 2.2, dy: 0.6)), Frame(lump, .closed, .round, look: CGVector(dx: 2.2, dy: 0.6)),
                Frame(lump, .closed), Frame(lump, .closed),
            ], [0, 0.25, 0.32, 0.45, 0.7, 0.78, 1])
        case .rollOver:
            // A half turn: his upside-down eyes come round as his normal
            // sleeping ones, and he ends as the lump, the right way up.
            Script(2.6, [
                Frame(heavyLeft, .back, look: CGVector(dx: -3, dy: 0)), Frame(flipped, .back),
                Frame(turning, .back, up: 5.5, turn: 90), Frame(turning, .back, up: 4, turn: 140),
                Frame(flipped, .back, turn: 180),
            ], [0, 0.3, 0.55, 0.75, 1])
        case .rollBack:
            Move.rollOver.script.reversed
        case .glanceLeft:
            glance(-1)
        case .glanceRight:
            glance(1)
        case .perk:
            perkUp
        case .jump:
            // Weight: a slow, deep crouch, a quick take-off, a hang at the top,
            // a fall that speeds up and a heavy landing that squashes him wide.
            Script(2, [
                Frame(lump, .round), Frame(crouch, .round), Frame(launch, .happy, up: 3), Frame(hopUp, .happy, up: 5),
                Frame(apex, .happy, up: 5.2), Frame(falling, .happy, up: 1.5), Frame(landed, .squeeze),
                Frame(rebound, .round), Frame(settled, .round), Frame(lump, .round),
            ], [0, 0.2, 0.3, 0.4, 0.48, 0.6, 0.64, 0.74, 0.84, 1], easings: [.inOut, .out, .out, .inOut, .gravity, .out, .inOut, .inOut, .inOut])
        case .backflip:
            // Higher than the jump and quicker off the ground. In the air he
            // keeps his sitting shape while his face rolls up over his back
            // and comes in again from below; he stretches on the way down and
            // hits the ground. Once round, the roll stays at 1: going back to
            // 0 would roll his face over a second time.
            Script(2, [
                Frame(lump, .round), Frame(crouch, .round), Frame(launch, .round, up: 3),
                Frame(lump, .round, up: 6.5, roll: 0.2), Frame(lump, .round, up: 7, roll: 0.5),
                Frame(lump, .round, up: 6, roll: 0.8), Frame(falling, .round, up: 2, roll: 1),
                Frame(landed, .squeeze, roll: 1), Frame(rebound, .round, roll: 1), Frame(settled, .round, roll: 1),
                Frame(lump, .round, roll: 1),
            ], [0, 0.15, 0.22, 0.3, 0.4, 0.5, 0.6, 0.64, 0.74, 0.84, 1],
            easings: [.inOut, .out, .out, .inOut, .inOut, .gravity, .out, .inOut, .inOut, .inOut])
        case .yawn:
            Script(3, [
                Frame(lump, .round), Frame(yawnUp, .squeeze, mouth: true), Frame(yawnUp, .squeeze, mouth: true),
                Frame(lump, .relax), Frame(lump, .round),
            ], [0, 0.2, 0.55, 0.75, 1])
        case .shake:
            shudder
        case .combo:
            // The jump up to its landing, which serves as the backflip's
            // crouch; the backflip up to its landing, which serves as the
            // stretch's squash; then perking up.
            chain([(Move.jump.script, 0...6), (Move.backflip.script, 2...7), (perkUp, 2...(perkUp.frames.count - 1))])
        case .bothered:
            laugh
        case .shaping:
            rolledShaping()
        }
    }
}

// MARK: - Shaping

/// A shape he turns into: its outline, where his eyes sit in it and how far
/// apart, the eyes he strains with while he holds it, and the pleased ones
/// once he's back.
struct Shaped {
    var outline: Outline
    var eyes: CGPoint
    var spacing: Double
    var holding: Eye
    var after: Eye
}

/// A shape about his own area, rolled anew each time: a rounded circle, oval,
/// square, diamond, triangle, pentagon or hexagon, made lopsided, perhaps
/// bent into a bowl, an arch or a banana, or dented. Its curves stay gentle,
/// so no outline crosses itself, and it's never taller than the bar has room
/// for.
func shape<R: RandomNumberGenerator>(using rng: inout R) -> Shaped {
    func roll(_ range: ClosedRange<Double>) -> Double {
        Double.random(in: range, using: &rng)
    }
    // A regular polygon's radius at angle t, with a corner at `corner`.
    func polygon(_ sides: Double, corner: Double) -> (Double) -> Double {
        { t in
            let k = 2 * .pi / sides
            let u = ((t - corner).truncatingRemainder(dividingBy: k) + k).truncatingRemainder(dividingBy: k)
            return cos(.pi / sides) / cos(u - .pi / sides)
        }
    }
    let bases: [(radius: (Double) -> Double, sx: Double, sy: Double)] = [
        ({ _ in 1 }, 1, 1),
        ({ _ in 1 }, 1.4, 0.72),
        (polygon(4, corner: -.pi / 4), 1, 1),
        (polygon(4, corner: -.pi / 2), 1.15, 0.95),
        (polygon(3, corner: -.pi / 2), 1, 0.9),
        (polygon(5, corner: -.pi / 2), 1, 1),
        (polygon(6, corner: 0), 1.1, 0.9),
    ]
    let base = bases.randomElement(using: &rng)!
    // Bending suits the long oval: a bowl, an arch or a banana.
    let long = base.sx > 1.2
    let kind = roll(0...1)
    let bend = long
        ? (kind < 0.35 ? roll(0.45...0.7) : kind < 0.7 ? -roll(0.45...0.7) : roll(0...0.2))
        : (kind < 0.25 ? roll(0...0.25) : 0)
    let dent = roll(0...1) < 0.3 ? roll(0.18...0.3) : 0
    let dentAt = -.pi / 2 + roll(-0.8...0.8)
    let phase2 = roll(0...2 * .pi), phase3 = roll(0...2 * .pi)
    let wobble2 = roll(0.03...0.08), wobble3 = roll(0.02...0.06)
    let lean = roll(-0.09...0.09)
    let roundness = roll(0.12...0.24)
    // His 16 points, clockwise from the middle of the ground.
    var points: Outline = (0..<16).map { i in
        let t = .pi / 2 - 2 * .pi * Double(i) / 16
        var r = base.radius(t) * (1 - roundness) + 0.9 * roundness
        r *= 1 + wobble2 * sin(2 * t + phase2) + wobble3 * sin(3 * t + phase3)
        r *= 1 - dent * pow(max(0, cos(t - dentAt)), 3)
        let x = r * cos(t) * base.sx
        let y = r * sin(t) * base.sy - bend * x * x
        return CGPoint(x: x + lean * y, y: y)
    }
    let k = (area(lump) / area(points)).squareRoot()
    points = scaled(points, k, k)
    // Taller than the bar has room for: squatter and wider, keeping his area.
    let tall = ((points.map(\.y).max()! - points.map(\.y).min()!) / 18.5)
    if tall > 1 {
        points = scaled(points, tall, 1 / tall)
    }
    let ground = points.map(\.y).max()!
    let middle = (points.map(\.x).min()! + points.map(\.x).max()!) / 2
    points = points.map { CGPoint(x: $0.x - middle, y: $0.y - ground + 0.3) }

    // His eyes sit halfway up the shape's middle, as far apart as he likes
    // while both still have room around them.
    let height = (points[0].y + points[8].y) / 2
    let across = crossings(points, atY: height)
    let centre = (across.min()! + across.max()!) / 2
    let holding = [Eye.round, .wide, .squeeze].randomElement(using: &rng)!
    let wanted = holding == .round ? [2.7, 5.4].randomElement(using: &rng)! : [2.7, 3.8, 5.4].randomElement(using: &rng)!
    let spacing = stride(from: wanted, to: 2.5, by: -0.25).first { s in
        [centre - s, centre + s].allSatisfy { x in
            let ys = crossings(points.map { CGPoint(x: $0.y, y: $0.x) }, atY: x)
            return ys.contains { $0 < height - 3 } && ys.contains { $0 > height + 3 }
                && across.contains { $0 < x - 3 } && across.contains { $0 > x + 3 }
        }
    } ?? 2.5
    let after = [Eye.happy, .relax].randomElement(using: &rng)!
    return Shaped(outline: points, eyes: CGPoint(x: centre, y: height), spacing: spacing, holding: holding, after: after)
}

/// Shaping: a squash, then one to three shapes rolled for this time, each
/// held for a breath, straining, flowing straight from one into the next;
/// then back to himself, pleased.
private func rolledShaping() -> Script {
    var rng = SystemRandomNumberGenerator()
    var frames = [Frame(lump, .round), Frame(squash, .round)]
    var seconds = [0, 0.45]
    var after = Eye.happy
    for _ in 0..<Int.random(in: 1...3, using: &rng) {
        let shape = shape(using: &rng)
        after = shape.after
        let top = shape.outline.map(\.y).min()!
        func holding(_ outline: Outline, _ k: Double) -> Frame {
            // `look` moves his eyes from where they'd sit on the lump to the
            // shape's middle.
            var frame = Frame(outline, shape.holding, look: CGVector(dx: shape.eyes.x, dy: k * (shape.eyes.y - top * 0.52)))
            frame.spacing = shape.spacing
            return frame
        }
        frames += [holding(shape.outline, 1), holding(scaled(shape.outline, 1.02, 0.95), 0.95), holding(shape.outline, 1), holding(shape.outline, 1)]
        for step in [0.8, 0.8, 0.8, 0.55] {
            seconds.append(seconds.last! + step)
        }
    }
    frames += [Frame(squash, after), Frame(lump, after), Frame(lump, after), Frame(lump, .round)]
    for step in [0.55, 0.45, 0.9, 0.33] {
        seconds.append(seconds.last! + step)
    }
    let duration = seconds.last!
    return Script(duration, frames, seconds.map { $0 / duration },
                  easings: [.inOut, .out] + Array(repeating: .inOut, count: frames.count - 3))
}

private func area(_ points: Outline) -> Double {
    abs(points.indices.reduce(0) { sum, i in
        let p = points[i], q = points[(i + 1) % points.count]
        return sum + p.x * q.y - q.x * p.y
    }) / 2
}

/// Where the closed outline through `points` crosses the line at `y`: the
/// x of each crossing.
private func crossings(_ points: Outline, atY y: Double) -> [Double] {
    points.indices.compactMap { i in
        let p = points[i], q = points[(i + 1) % points.count]
        guard (p.y - y) * (q.y - y) <= 0, p.y != q.y else { return nil }
        return p.x + (y - p.y) / (q.y - p.y) * (q.x - p.x)
    }
}

/// Pieces of scripts played back to back as one: each from one key pose to
/// another, at its own pace, joined by a quick step. After a piece ending
/// with his face rolled round (1, the same as 0), later poses keep it at 1,
/// so going back to 0 doesn't roll his face over a second time.
private func chain(_ pieces: [(Script, ClosedRange<Int>)]) -> Script {
    var frames: [Frame] = []
    var moments: [Double] = []
    var easings: [Easing] = []
    var clock = 0.0
    var rolled = false
    for (script, range) in pieces {
        for i in range {
            var frame = script.frames[i]
            if rolled {
                frame.roll = 1
            }
            if !frames.isEmpty {
                let joining = i == range.lowerBound
                clock += joining ? 0.08 : (script.times[i] - script.times[i - 1]) * script.duration
                easings.append(joining ? .out : script.easings[i - 1])
            }
            frames.append(frame)
            moments.append(clock)
        }
        rolled = rolled || frames.last?.roll == 1
    }
    return Script(clock, frames, moments.map { $0 / clock }, easings: easings)
}

/// Hovered over: he rolls his eyes, each eye once round its own spot, the
/// left one clockwise and the right one counterclockwise, then giggles, ^^
/// eyes and his shoulders shaking in quick small bounces.
private let laugh: Script = {
    // Starting at the top; in y-down points a growing angle goes clockwise.
    // Each circle sits a little further out from his middle, so the eyes
    // swing wide yet miss each other when both come round toward his nose.
    let steps = 8
    let rolling = (0...steps).map { k -> Frame in
        let angle = -Double.pi / 2 + 2 * .pi * Double(k) / Double(steps)
        var frame = Frame(lump, .round)
        frame.mirrored = CGVector(dx: -0.8 + 2 * cos(angle), dy: 1.7 * sin(angle))
        return frame
    }
    let shakes = 9
    let giggle = (1...shakes).map { k in
        k % 2 == 1 ? Frame(scaled(lump, 1.03, 0.92), .happy) : Frame(scaled(lump, 0.98, 1.05), .happy, up: 1.2)
    }
    let frames = [Frame(lump, .round)] + rolling + giggle + [Frame(lump, .happy), Frame(lump, .round)]
    // The roll takes 0.8 of the 2.4 seconds.
    let times = [0.0] + (0...steps).map { 0.04 + 0.8 / 2.4 * Double($0) / Double(steps) }
        + (1...shakes).map { 0.4 + 0.46 * Double($0 - 1) / Double(shakes - 1) } + [0.93, 1]
    let easings = [Easing.inOut] + Array(repeating: Easing.linear, count: steps) + [.out]
        + Array(repeating: Easing.linear, count: shakes - 1) + [.inOut, .inOut]
    return Script(2.4, frames, times, easings: easings)
}()

/// Perking up: a squash, up into the pear with a little overshoot, the
/// jiggle's waves running through him, and back down.
private let perkUp: Script = {
    let steps = 8
    let frames = [Frame(lump, .round), Frame(squash, .round), Frame(overshoot, .happy), Frame(tall, .happy)]
        + waves(steps) + [Frame(tall, .happy), Frame(squash, .round), Frame(lump, .round)]
    let times = [0.0, 0.1, 0.28, 0.36] + (1...steps).map { 0.36 + 0.38 * Double($0) / Double(steps) } + [0.8, 0.9, 1]
    let easings = [Easing.inOut, .inOut, .inOut, .out] + Array(repeating: Easing.linear, count: steps - 1) + [.inOut, .inOut, .inOut]
    return Script(3.4, frames, times, easings: easings)
}()

/// Waves running through him, perked up, while he bounces a little:
/// `steps` poses, fading out, deep enough to see at one pixel per point.
private func waves(_ steps: Int) -> [Frame] {
    (1...steps).map { k in
        let fade = 1 - Double(k) / Double(steps + 1)
        return Frame(rippled(tall, phase: Double(k) * 1.3, depth: 3.5 * fade), .happy, up: k % 2 == 0 ? 1.5 * fade : 0)
    }
}

/// Brrrr: waves run through him from side to side while he sways, deep
/// enough to see at one pixel per point, strongest at first and dying out.
private let shudder: Script = {
    let steps = 16
    let frames = (0...steps).map { k -> Frame in
        guard k > 0, k < steps else { return Frame(lump, .round) }
        let fade = 1 - Double(k) / Double(steps)
        let sway = (k % 2 == 0 ? 1.0 : -1.0) * 0.12 * fade
        return Frame(rippled(leaning(lump, sway), phase: Double(k) * 1.3, depth: 5 * fade), k < steps - 2 ? .cringe : .round)
    }
    return Script(1.3, frames, (0...steps).map { Double($0) / Double(steps) }, easings: Array(repeating: .linear, count: steps))
}()

/// `shape` with a wave running through it from side to side: each point
/// pushed out from his middle by up to `depth` points, `phase` along the
/// wave. Dips go half as deep, so he doesn't pinch through; bumps on top
/// rise a little less than the full depth; sideways the push is smaller, so
/// he stays inside his item; points on the ground stay on it.
private func rippled(_ shape: Outline, phase: Double, depth: Double) -> Outline {
    shape.map { p in
        let dx = p.x, dy = p.y - turnCentre
        let length = max((dx * dx + dy * dy).squareRoot(), 0.001)
        let wave = sin(p.x / 2.2 - phase)
        let push = depth * (wave < 0 ? wave / 2 : wave)
        let up = push > 0 && dy < 0 ? 0.7 : 1
        return CGPoint(x: p.x + 0.6 * dx / length * push, y: min(p.y + up * dy / length * push, max(p.y, 0)))
    }
}

/// A quick look aside, leaning that way a little: `side` -1 left, 1 right.
private func glance(_ side: Double) -> Script {
    let aside = Frame(leaning(lump, 0.06 * side), .round, look: CGVector(dx: 3 * side, dy: 0.4))
    return Script(2.4, [Frame(lump, .relax), aside, aside, Frame(lump, .round), Frame(lump, .round)], [0, 0.12, 0.55, 0.7, 1])
}

// MARK: - Paths

/// The paths Core Animation plays for one moment: his body, and the mask
/// that cuts his eyes, mouth and sweat drop out of it.
struct Shapes {
    var body: CGPath
    var mask: CGPath
}

/// `script` as a series of shapes, `rate` a second, to be played in order.
/// `gaze` moves his eyes on top of the script's own looking.
func shapes(_ script: Script, rate: Double = 30, gaze: CGVector = .zero, in size: CGSize) -> [Shapes] {
    let count = max(2, Int((script.duration * rate).rounded()) + 1)
    return (0..<count).map { k in
        let u = Double(k) / Double(count - 1)
        return shapes(at(script, u), gaze: gaze, in: size)
    }
}

/// The pose `u` of the way (0 to 1) through `script`. Outlines, looking,
/// lifting and turning glide from pose to pose; eyes, mouth and drop change
/// at each key pose.
func at(_ script: Script, _ u: Double) -> Frame {
    let times = script.times
    var i = 0
    while i < times.count - 2, u > times[i + 1] {
        i += 1
    }
    let span = times[i + 1] - times[i]
    let e = script.easings[i](span > 0 ? min(max((u - times[i]) / span, 0), 1) : 1)
    let a = script.frames[i], b = script.frames[i + 1]
    func mix(_ x: Double, _ y: Double) -> Double { x + (y - x) * e }
    var frame = u >= 1 ? b : a
    frame.outline = zip(a.outline, b.outline).map { CGPoint(x: mix($0.x, $1.x), y: mix($0.y, $1.y)) }
    frame.look = CGVector(dx: mix(a.look.dx, b.look.dx), dy: mix(a.look.dy, b.look.dy))
    frame.up = mix(a.up, b.up)
    frame.turn = mix(a.turn, b.turn)
    frame.roll = mix(a.roll, b.roll)
    frame.mirrored = CGVector(dx: mix(a.mirrored.dx, b.mirrored.dx), dy: mix(a.mirrored.dy, b.mirrored.dy))
    frame.spacing = mix(a.spacing, b.spacing)
    return frame
}

/// The body and mask paths of `frame`, in a space `size` with y down, the
/// height of the whole menu bar: at rest his bottom lines up with the other
/// icons'. A pose that would rise past the top of the bar is
/// squeezed toward his ground just enough to fit, so a short bar gets
/// squatter moves rather than clipped ones.
func shapes(_ frame: Frame, gaze: CGVector = .zero, in size: CGSize) -> Shapes {
    // Centred, then lowered by 2 points: the lump is shorter than other
    // icons, so centred his bottom sits above theirs.
    let ground = size.height / 2 - turnCentre + 2
    let centre = size.width / 2
    let angle = frame.turn * .pi / 180
    // Turn around his middle, lift, then place him in the view.
    func place(_ p: CGPoint) -> CGPoint {
        let y = p.y - turnCentre
        let x = p.x * cos(angle) - y * sin(angle)
        let turned = turnCentre + p.x * sin(angle) + y * cos(angle)
        return CGPoint(x: centre + x, y: ground + turned - frame.up)
    }
    let placed = frame.outline.map(place)
    // Half a point clear of the top of the bar.
    let top = placed.map(\.y).min() ?? 0
    let fit = top < 0.5 ? (ground - 0.5) / (ground - top) : 1
    var squeeze = CGAffineTransform(translationX: 0, y: ground).scaledBy(x: 1, y: fit).translatedBy(x: 0, y: -ground)
    let body = smooth(placed.map { $0.applying(squeeze) })
    let outlineTop = frame.outline.map(\.y).min() ?? 0
    let eyes = CGPoint(x: frame.look.dx + gaze.dx, y: outlineTop * 0.52 + frame.look.dy + gaze.dy + faceRoll(frame.roll))
    let mask = CGMutablePath()
    mask.addRect(CGRect(x: -100, y: -100, width: 300, height: 300))
    let turnAndPlace = { (offset: CGPoint) -> CGAffineTransform in
        let at = place(CGPoint(x: eyes.x + offset.x, y: eyes.y + offset.y))
        return CGAffineTransform(translationX: at.x, y: at.y).rotated(by: angle)
    }
    let own = frame.mirrored
    mask.addPath(eye(frame.left, mirrored: false), transform: turnAndPlace(CGPoint(x: -frame.spacing + own.dx, y: own.dy)))
    mask.addPath(eye(frame.right, mirrored: true), transform: turnAndPlace(CGPoint(x: frame.spacing - own.dx, y: own.dy)))
    if frame.mouth {
        mask.addEllipse(in: CGRect(x: -1.4, y: 1.5, width: 2.8, height: 3.4), transform: turnAndPlace(.zero))
    }
    if frame.drop {
        let drop = CGMutablePath()
        drop.move(to: CGPoint(x: 9.6, y: -3.6))
        drop.addQuadCurve(to: CGPoint(x: 9.6, y: 0.7), control: CGPoint(x: 7.6, y: -0.5))
        drop.addQuadCurve(to: CGPoint(x: 9.6, y: -3.6), control: CGPoint(x: 11.6, y: -0.5))
        mask.addPath(drop, transform: turnAndPlace(.zero))
    }
    return Shapes(body: body, mask: mask.copy(using: &squeeze) ?? mask)
}

/// One eye, centred on 0, as a filled path; lines are outlined so the mask
/// cuts them out like the round eye.
private func eye(_ eye: Eye, mirrored: Bool) -> CGPath {
    func line(_ width: Double, _ draw: (CGMutablePath) -> Void) -> CGPath {
        let path = CGMutablePath()
        draw(path)
        return path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10).normalized()
    }
    switch eye {
    case .round:
        return CGPath(ellipseIn: CGRect(x: -2.15, y: -2.15, width: 4.3, height: 4.3), transform: nil)
    case .relax:
        return line(1.5) {
            $0.move(to: CGPoint(x: -2.2, y: -0.7))
            $0.addQuadCurve(to: CGPoint(x: 2.2, y: -0.7), control: CGPoint(x: 0, y: 2.4))
        }
    case .happy:
        return line(1.6) {
            $0.move(to: CGPoint(x: -1.9, y: 1.1))
            $0.addQuadCurve(to: CGPoint(x: 1.9, y: 1.1), control: CGPoint(x: 0, y: -2.9))
        }
    case .closed:
        return line(1.5) {
            $0.move(to: CGPoint(x: -2, y: 0))
            $0.addQuadCurve(to: CGPoint(x: 2, y: 0), control: CGPoint(x: 0, y: 0.9))
        }
    case .back:
        return line(1.5) {
            $0.move(to: CGPoint(x: -2, y: 0))
            $0.addQuadCurve(to: CGPoint(x: 2, y: 0), control: CGPoint(x: 0, y: -0.9))
        }
    case .squeeze:
        let side = mirrored ? -1.0 : 1.0
        return line(1.5) {
            $0.move(to: CGPoint(x: -1.3 * side, y: -1.4))
            $0.addLine(to: CGPoint(x: 1.3 * side, y: 0))
            $0.addLine(to: CGPoint(x: -1.3 * side, y: 1.4))
        }
    case .cringe:
        let side = mirrored ? -1.0 : 1.0
        return line(1.7) {
            $0.move(to: CGPoint(x: -1.9 * side, y: -2))
            $0.addLine(to: CGPoint(x: 1.9 * side, y: 0))
            $0.addLine(to: CGPoint(x: -1.9 * side, y: 2))
        }
    case .lidded:
        let r = 2.15, lid = asin(0.4 / r)
        let path = CGMutablePath()
        path.addRelativeArc(center: .zero, radius: r, startAngle: .pi + lid, delta: -(.pi + 2 * lid))
        path.closeSubpath()
        return path
    case .wide:
        // The pupil sits inside the hole, so with the even-odd rule it stays
        // part of him.
        let path = CGMutablePath()
        path.addEllipse(in: CGRect(x: -2.6, y: -2.6, width: 5.2, height: 5.2))
        path.addEllipse(in: CGRect(x: -0.9, y: -0.9, width: 1.8, height: 1.8))
        return path
    }
}

/// A smooth closed curve through `points` (Catmull-Rom).
private func smooth(_ points: [CGPoint]) -> CGPath {
    let path = CGMutablePath()
    let count = points.count
    func at(_ i: Int) -> CGPoint { points[(i + count) % count] }
    path.move(to: points[0])
    for i in 0..<count {
        let p0 = at(i - 1), p1 = at(i), p2 = at(i + 1), p3 = at(i + 2)
        path.addCurve(
            to: p2,
            control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
            control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
        )
    }
    path.closeSubpath()
    return path
}
