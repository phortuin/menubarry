import Foundation
import Testing

struct NeedsTests {
    let hour: TimeInterval = 3600
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return calendar
    }

    func time(_ hour: Int, _ minute: Int = 0, day: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    @Test func needsDropOverUseTime() {
        var pet = Pet()
        pet.pass(hour, resting: false, energyRate: 1)
        // An hour of a 5-hour Hunger, 4-hour Fun, 10-hour Energy and 6-hour Clean.
        #expect(abs(pet.hunger - 0.8) < 1e-9)
        #expect(abs(pet.fun - 0.75) < 1e-9)
        #expect(abs(pet.energy - 0.9) < 1e-9)
        #expect(abs(pet.clean - 5.0 / 6) < 1e-9)
    }

    @Test func restingRefillsEnergyAndPausesTheRest() {
        var pet = Pet(hunger: 0.5, fun: 0.5, energy: 0.2, clean: 0.5)
        pet.pass(hour, resting: true, energyRate: 1)
        #expect(pet.hunger == 0.5)
        #expect(pet.fun == 0.5)
        #expect(pet.clean == 0.5)
        #expect(abs(pet.energy - 0.7) < 1e-9)
    }

    @Test func heWakesUpOnceEnergyIsFull() {
        var pet = Pet(energy: 0.9, asleep: true)
        pet.pass(hour, resting: true, energyRate: 1)
        #expect(pet.energy == 1)
        #expect(!pet.asleep)
    }

    @Test func aFasterRhythmDrainsEnergyFaster() {
        var pet = Pet()
        pet.pass(hour, resting: false, energyRate: 2.5)
        #expect(abs(pet.energy - 0.75) < 1e-9)
    }

    @Test func anEmptyNeedMakesHimSickAfterAnHourOfUse() {
        var pet = Pet(hunger: 0)
        pet.pass(59 * 60, resting: false, energyRate: 1)
        #expect(!pet.sick)
        pet.pass(60, resting: false, energyRate: 1)
        #expect(pet.sick)
    }

    @Test func fillingTheNeedStartsTheHourOver() {
        var pet = Pet(hunger: 0)
        pet.pass(50 * 60, resting: false, energyRate: 1)
        pet.feed(at: time(10))
        pet.pass(60, resting: false, energyRate: 1)
        pet.hunger = 0
        pet.pass(50 * 60, resting: false, energyRate: 1)
        #expect(!pet.sick)
    }

    @Test func medicineCures() {
        var pet = Pet(hunger: 0)
        pet.pass(2 * hour, resting: false, energyRate: 1)
        #expect(pet.sick)
        pet.giveMedicine(at: time(10))
        #expect(!pet.sick)
        #expect(pet.neglect == 0)
    }

    @Test func theMessComesWhenCleanDrops() {
        var pet = Pet(clean: 0.41)
        #expect(!pet.mess)
        pet.clean = 0.4
        #expect(pet.mess)
        pet.cleanUp(at: time(10))
        #expect(!pet.mess)
    }

    @Test func heWantsCoffeeFromNineUntilNoonUntilHeHasHadIt() {
        var pet = Pet()
        #expect(!pet.wantsCoffee(at: time(8, 59), calendar: calendar))
        #expect(pet.wantsCoffee(at: time(9), calendar: calendar))
        #expect(!pet.wantsCoffee(at: time(12), calendar: calendar))
        pet.giveCoffee(at: time(9, 30))
        #expect(!pet.wantsCoffee(at: time(10), calendar: calendar))
        #expect(pet.wantsCoffee(at: time(9, 30, day: 10), calendar: calendar))
    }

    @Test func theDayWearsOn() {
        #expect(rhythm(at: time(10), calendar: calendar) == Rhythm())
        #expect(rhythm(at: time(13, 30), calendar: calendar).energyRate == 1.5)
        #expect(rhythm(at: time(14), calendar: calendar) == Rhythm())
        #expect(rhythm(at: time(17), calendar: calendar).energyRate == 1.5)
        #expect(rhythm(at: time(17), calendar: calendar).tired == false)
        #expect(rhythm(at: time(20), calendar: calendar).tired)
        #expect(rhythm(at: time(2), calendar: calendar).tired)
        #expect(rhythm(at: time(6), calendar: calendar) == Rhythm())
    }

    @Test func moodsGoInOrderOfWeight() {
        let afternoon = time(15)
        let mac = MacState()
        #expect(mood(of: Pet(), mac: mac, at: afternoon, calendar: calendar) == .content)
        #expect(mood(of: Pet(hunger: 0, sick: true), mac: mac, at: afternoon, calendar: calendar) == .sick)
        #expect(mood(of: Pet(asleep: true, sick: true), mac: mac, at: afternoon, calendar: calendar) == .sick)
        #expect(mood(of: Pet(hunger: 0), mac: MacState(busy: true), at: afternoon, calendar: calendar) == .busy)
        #expect(mood(of: Pet(hunger: 0, clean: 0), mac: mac, at: afternoon, calendar: calendar) == .hungry)
        #expect(mood(of: Pet(clean: 0), mac: mac, at: afternoon, calendar: calendar) == .dirty)
        #expect(mood(of: Pet(fun: 0), mac: mac, at: time(21), calendar: calendar) == .tired)
        #expect(mood(of: Pet(fun: 0), mac: mac, at: afternoon, calendar: calendar) == .bored)
        #expect(mood(of: Pet(hunger: 0), mac: mac, at: time(9, 30), calendar: calendar) == .coffee)
        #expect(mood(of: Pet(), mac: MacState(away: true), at: afternoon, calendar: calendar) == .dozing)
    }

    @Test func heLooksHappyForAWhileAfterCare() {
        var pet = Pet(hunger: 0.5)
        pet.feed(at: time(15))
        #expect(mood(of: pet, mac: MacState(), at: time(15, 9), calendar: calendar) == .happy)
        #expect(mood(of: pet, mac: MacState(), at: time(15, 11), calendar: calendar) == .content)
    }
}
