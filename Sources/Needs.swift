import Foundation

/// Barry's needs and what he is up to, as saved between launches. Each need
/// is how well it is met: 1 full, 0 empty.
struct Pet: Codable, Equatable {
    var hunger = 1.0
    var fun = 1.0
    var energy = 1.0
    var clean = 1.0
    /// Put to bed: Energy refills and the other needs wait.
    var asleep = false
    var sick = false
    /// Use time, in seconds, that a need has been empty without a break.
    var neglect: TimeInterval = 0
    var lastCoffee: Date?
    /// He looks happy until then, after being looked after.
    var happyUntil: Date?

    /// The mess beside him, there once Clean has dropped this far.
    var mess: Bool { clean <= 0.4 }

    /// Lets `seconds` of the Mac's time pass. Needs only drop while you use
    /// the Mac; `resting` (asleep, or you're away) refills Energy instead and
    /// pauses the rest. `energyRate` speeds up how fast Energy drops, from
    /// the daily rhythm.
    mutating func pass(_ seconds: TimeInterval, resting: Bool, energyRate: Double) {
        let hours = seconds / 3600
        if resting {
            energy = min(1, energy + hours / Self.energyRefillHours)
            if asleep, energy == 1 {
                asleep = false
            }
            return
        }
        hunger = max(0, hunger - hours / Self.hungerHours)
        fun = max(0, fun - hours / Self.funHours)
        energy = max(0, energy - hours * energyRate / Self.energyHours)
        clean = max(0, clean - hours / Self.cleanHours)
        if [hunger, fun, energy, clean].contains(0) {
            neglect += seconds
            if neglect >= Self.sickAfter {
                sick = true
            }
        } else {
            neglect = 0
        }
    }

    mutating func feed(at now: Date) {
        hunger = min(1, hunger + 0.4)
        cheer(at: now)
    }

    mutating func play(at now: Date) {
        fun = min(1, fun + 0.4)
        energy = max(0, energy - 0.05)
        cheer(at: now)
    }

    mutating func giveCoffee(at now: Date) {
        energy = min(1, energy + 0.3)
        lastCoffee = now
        cheer(at: now)
    }

    mutating func cleanUp(at now: Date) {
        clean = 1
        cheer(at: now)
    }

    mutating func giveMedicine(at now: Date) {
        sick = false
        neglect = 0
        cheer(at: now)
    }

    /// From 9:00 until noon, until he has had his coffee that day.
    func wantsCoffee(at now: Date, calendar: Calendar = .current) -> Bool {
        guard (9..<12).contains(calendar.component(.hour, from: now)) else { return false }
        guard let lastCoffee else { return true }
        return !calendar.isDate(lastCoffee, inSameDayAs: now)
    }

    private mutating func cheer(at now: Date) {
        happyUntil = now.addingTimeInterval(10 * 60)
    }

    // Hours of use from full to empty, with nothing done about it.
    static let hungerHours = 5.0
    static let funHours = 4.0
    static let energyHours = 10.0
    static let cleanHours = 6.0
    /// Hours of rest from empty to full Energy.
    static let energyRefillHours = 2.0
    /// Use time with a need empty before he gets sick.
    static let sickAfter: TimeInterval = 60 * 60
}

/// How the time of day weighs on Barry, fitted to work hours: a dip after
/// lunch, tired after 16:00, properly tired after 20:00 and through the night.
struct Rhythm: Equatable {
    /// How much faster than normal Energy drops.
    var energyRate = 1.0
    /// About how often he yawns, if at all.
    var yawnEvery: TimeInterval?
    /// Whether he looks tired whatever his Energy.
    var tired = false
}

func rhythm(at date: Date, calendar: Calendar = .current) -> Rhythm {
    switch calendar.component(.hour, from: date) {
    case 20..., ..<6:
        Rhythm(energyRate: 2.5, yawnEvery: 4 * 60, tired: true)
    case 16..<20:
        Rhythm(energyRate: 1.5, yawnEvery: 10 * 60)
    case 13..<14:
        Rhythm(energyRate: 1.5, yawnEvery: 15 * 60)
    default:
        Rhythm()
    }
}

/// What the Mac is up to, as far as Barry notices.
struct MacState: Equatable {
    /// No mouse or keyboard for a while: he dozes.
    var away = false
    /// High CPU load or critical memory pressure.
    var busy = false
    /// On battery, below 20%.
    var drained = false
}

enum Mood: String, CaseIterable {
    case content, happy, coffee, hungry, bored, tired, yawning, dirty, sick
    case asleep, dozing, drained, busy, playing, eating
    /// The pointer moving over him for a while: he bobs with happy eyes.
    case petted

    /// He gets up on his feet for the lively moods; for the others he sits as
    /// the plain pill.
    var stands: Bool {
        switch self {
        case .happy, .coffee, .busy, .playing, .eating, .petted: true
        default: false
        }
    }
}

/// The mood that shows, the first that applies in order of weight. Playing,
/// eating, yawning and petted are short reactions the menu bar adds on top.
func mood(of pet: Pet, mac: MacState, at now: Date, calendar: Calendar = .current) -> Mood {
    let low = 0.3
    if pet.sick { return .sick }
    if pet.asleep { return .asleep }
    if mac.away { return .dozing }
    if mac.busy { return .busy }
    if mac.drained { return .drained }
    if pet.wantsCoffee(at: now, calendar: calendar) { return .coffee }
    if pet.hunger < low { return .hungry }
    if pet.mess { return .dirty }
    if pet.energy < low || rhythm(at: now, calendar: calendar).tired { return .tired }
    if pet.fun < low { return .bored }
    if let happyUntil = pet.happyUntil, now < happyUntil { return .happy }
    return .content
}
