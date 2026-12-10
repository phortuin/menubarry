import Foundation

/// What Barry is while nothing happens; it plays on repeat.
enum Loop: String {
    case asleep, back, resting, awake, flustered, droopy
}

/// Something Barry does once, after which he goes back to his loop.
enum Move: String {
    case wake, fallAsleep, oneEye, rollOver, rollBack
    case glanceLeft, glanceRight, perk, jump, backflip, yawn, bothered
    /// Brrrr: a shiver, when you click him again while he's still reacting.
    case shake
    /// A jump, straight into a backflip, straight into perking up.
    case combo

    /// Whether this is him reacting to you, which another click interrupts
    /// with a shake.
    var isReaction: Bool {
        switch self {
        case .jump, .perk, .backflip, .bothered, .shake, .combo: true
        default: false
        }
    }
}

/// What the Mac is up to, as far as Barry notices.
struct MacState: Equatable {
    /// No mouse or keyboard for a while.
    var away = false
    /// High CPU load or critical memory pressure.
    var busy = false
    /// On battery, below 20%.
    var drained = false
}

/// Barry's day: which loop he's in, when it ends, and when he next does
/// something. Each call takes the time and a die (a number from 0 to 1) and
/// returns the moves to play, in order; `loop` is where he ends up.
struct Life {
    private(set) var loop = Loop.awake
    private(set) var loopEnds: Date
    private(set) var nextMove: Date
    /// After you bother him he's lively until then: awake, quicker to move.
    private(set) var livelyUntil: Date?
    private var away = false

    init(at now: Date) {
        loopEnds = now.addingTimeInterval(3 * 60)
        nextMove = now.addingTimeInterval(60)
    }

    func isLively(at now: Date) -> Bool {
        livelyUntil.map { now < $0 } ?? false
    }

    /// Lets his day go on: called now and then, with what the Mac is up to.
    mutating func tick(at now: Date, mac: MacState, calendar: Calendar = .current, dice: () -> Double) -> [Move] {
        let part = PartOfDay(at: now, calendar: calendar)
        if mac.away {
            away = true
            loopEnds = .distantFuture
            guard loop != .asleep, loop != .back else { return [] }
            loop = .asleep
            return [.fallAsleep]
        }
        if away {
            away = false
            loop = .awake
            loopEnds = now.addingTimeInterval(awakeFor(part, dice))
            nextMove = now.addingTimeInterval(moveIn(now, dice))
            return [.wake]
        }
        if let moves = reactToMac(mac, at: now, part: part, dice: dice) {
            return moves
        }
        if now >= loopEnds {
            return endLoop(at: now, part: part, dice: dice)
        }
        guard now >= nextMove else { return [] }
        nextMove = now.addingTimeInterval(moveIn(now, dice))
        switch loop {
        case .awake:
            return [pickMove(part, dice)]
        case .resting:
            return dice() < 0.3 ? [.yawn] : []
        case .asleep:
            if dice() < 0.5 {
                return [.oneEye]
            }
            loop = .back
            return [.rollBack]
        case .back, .flustered, .droopy:
            return []
        }
    }

    /// The pointer resting on him: he rolls his eyes, then giggles, waking
    /// him if he sleeps.
    mutating func hover(at now: Date, dice: () -> Double) -> [Move] {
        bother(at: now, dice: dice) + [.bothered]
    }

    /// A click on him: a jump, perking up, or now and then a backflip,
    /// waking him if he sleeps.
    mutating func click(at now: Date, dice: () -> Double) -> [Move] {
        let moves = bother(at: now, dice: dice)
        let roll = dice()
        return moves + [roll < 0.4 ? .jump : roll < 0.8 ? .perk : .backflip]
    }

    /// A click while he's still reacting to you, `count` the clicks so far
    /// in this reaction, this one included: the first is just another
    /// reaction; after that he's had enough: brrrr.
    mutating func clickWhileReacting(at now: Date, count: Int, dice: () -> Double) -> [Move] {
        let moves = click(at: now, dice: dice)
        return count >= 2 ? [.shake] : moves
    }

    /// You switched apps: now and then he glances toward the app's menus.
    mutating func appSwitched(dice: () -> Double) -> [Move] {
        guard loop == .awake || loop == .resting, dice() < 0.35 else { return [] }
        return [.glanceLeft]
    }

    /// You started typing after a pause: he looks, or opens one eye.
    mutating func typingResumed(dice: () -> Double) -> [Move] {
        switch loop {
        case .asleep: [.oneEye]
        case .awake, .resting: [dice() < 0.5 ? .glanceLeft : .glanceRight]
        case .back, .flustered, .droopy: []
        }
    }

    private mutating func bother(at now: Date, dice: () -> Double) -> [Move] {
        livelyUntil = now.addingTimeInterval(Self.lively)
        nextMove = now.addingTimeInterval(moveIn(now, dice))
        var moves: [Move] = []
        switch loop {
        case .back:
            moves = [.rollOver, .wake]
        case .asleep:
            moves = [.wake]
        case .flustered, .droopy:
            return moves
        case .resting, .awake:
            break
        }
        loop = .awake
        loopEnds = now.addingTimeInterval(Self.lively + awakeFor(PartOfDay(at: now), dice))
        return moves
    }

    /// A busy Mac flusters him and a low battery makes him droop, unless he
    /// sleeps; nil when neither changes anything.
    private mutating func reactToMac(_ mac: MacState, at now: Date, part: PartOfDay, dice: () -> Double) -> [Move]? {
        guard loop != .asleep, loop != .back else { return nil }
        let wanted: Loop? = mac.busy ? .flustered : mac.drained ? .droopy : nil
        if let wanted {
            loop = wanted
            return []
        }
        if loop == .flustered || loop == .droopy {
            loop = .awake
            loopEnds = now.addingTimeInterval(awakeFor(part, dice))
            return []
        }
        return nil
    }

    private mutating func endLoop(at now: Date, part: PartOfDay, dice: () -> Double) -> [Move] {
        if isLively(at: now) {
            loopEnds = livelyUntil ?? now
            return []
        }
        switch loop {
        case .awake:
            loop = .resting
            loopEnds = now.addingTimeInterval(minutes(3...8, dice))
            return []
        case .resting:
            if dice() < part.sleepChance {
                loop = .asleep
                loopEnds = now.addingTimeInterval(minutes(5...15, dice) * part.sleepLonger)
                nextMove = now.addingTimeInterval(minutes(2...4, dice))
                return [.fallAsleep]
            }
            loop = .awake
            loopEnds = now.addingTimeInterval(awakeFor(part, dice))
            return []
        case .asleep:
            loop = .awake
            loopEnds = now.addingTimeInterval(awakeFor(part, dice))
            return [.wake]
        case .back:
            loop = .asleep
            loopEnds = now.addingTimeInterval(minutes(1...3, dice))
            return [.rollOver]
        case .flustered, .droopy:
            return []
        }
    }

    private func pickMove(_ part: PartOfDay, _ dice: () -> Double) -> Move {
        let yawn = part == .morning ? 1.0 : part == .afternoon ? 2.0 : 4.0
        let choices: [(Move, Double)] = [(.perk, 3), (.jump, 2.5), (.backflip, 1), (.combo, 0.5), (.yawn, yawn), (.glanceLeft, 0.75), (.glanceRight, 0.75)]
        var roll = dice() * choices.map(\.1).reduce(0, +)
        for (move, weight) in choices {
            roll -= weight
            if roll < 0 {
                return move
            }
        }
        return .perk
    }

    private func moveIn(_ now: Date, _ dice: () -> Double) -> TimeInterval {
        isLively(at: now) ? 15 + 15 * dice() : minutes(2...5, dice)
    }

    private func awakeFor(_ part: PartOfDay, _ dice: () -> Double) -> TimeInterval {
        minutes(2...6, dice) * part.awakeLonger
    }

    private func minutes(_ range: ClosedRange<Double>, _ dice: () -> Double) -> TimeInterval {
        60 * (range.lowerBound + (range.upperBound - range.lowerBound) * dice())
    }

    /// How long he stays lively after you bother him.
    static let lively: TimeInterval = 90
}

/// How the time of day weighs on him: lively in the morning, yawning more in
/// the afternoon, sleepy in the evening and at night.
enum PartOfDay {
    case morning, afternoon, evening

    init(at date: Date, calendar: Calendar = .current) {
        switch calendar.component(.hour, from: date) {
        case 6..<12: self = .morning
        case 12..<20: self = .afternoon
        default: self = .evening
        }
    }

    var sleepChance: Double {
        switch self {
        case .morning: 0.15
        case .afternoon: 0.3
        case .evening: 0.7
        }
    }

    var awakeLonger: Double {
        switch self {
        case .morning: 1.5
        case .afternoon: 1
        case .evening: 0.6
        }
    }

    var sleepLonger: Double {
        self == .evening ? 2 : 1
    }
}
