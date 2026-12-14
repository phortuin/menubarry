import Foundation
import Testing

struct LifeTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return calendar
    }

    func time(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: hour, minute: minute))!
    }

    /// A die that always rolls `value`.
    func rolls(_ value: Double) -> () -> Double {
        { value }
    }

    let calm = MacState()
    let away = MacState(away: true)

    @Test func aSecondClickInOneReactionIsAnotherReactionAThirdIsBrrrr() {
        var life = Life(at: time(10))
        #expect(life.clickWhileReacting(at: time(10, 1), count: 1, dice: rolls(0.2)) == [.jump])
        #expect(life.clickWhileReacting(at: time(10, 1), count: 2, dice: rolls(0.2)) == [.shake])
        #expect(life.clickWhileReacting(at: time(10, 1), count: 3, dice: rolls(0.2)) == [.shake])
    }

    @Test func onlyHisReactionsToYouCanBeInterruptedWithAShake() {
        let reactions = [Move.jump, .perk, .backflip, .bothered, .shake, .combo].filter(\.isReaction)
        let others = [Move.wake, .fallAsleep, .oneEye, .rollOver, .rollBack, .glanceLeft, .glanceRight, .yawn].filter(\.isReaction)
        #expect(reactions.count == 6)
        #expect(others.isEmpty)
    }

    @Test func goingAwayPutsHimToSleepOnce() {
        var life = Life(at: time(10))
        #expect(life.tick(at: time(10, 1), mac: away, calendar: calendar, dice: rolls(0.5)) == [.fallAsleep])
        #expect(life.loop == .asleep)
        #expect(life.tick(at: time(10, 2), mac: away, calendar: calendar, dice: rolls(0.5)).isEmpty)
    }

    @Test func leavingWhileHesOnHisBackLeavesHimThere() {
        var life = Life(at: time(21))
        _ = life.tick(at: time(21, 4), mac: calm, calendar: calendar, dice: rolls(0.5))
        _ = life.tick(at: time(21, 30), mac: calm, calendar: calendar, dice: rolls(0.5))
        _ = life.tick(at: time(21, 35), mac: calm, calendar: calendar, dice: rolls(0.8))
        #expect(life.loop == .back)
        #expect(life.tick(at: time(21, 36), mac: away, calendar: calendar, dice: rolls(0.5)).isEmpty)
        #expect(life.loop == .back)
    }

    @Test func comingBackWakesHim() {
        var life = Life(at: time(10))
        _ = life.tick(at: time(10, 1), mac: away, calendar: calendar, dice: rolls(0.5))
        #expect(life.tick(at: time(10, 20), mac: calm, calendar: calendar, dice: rolls(0.5)) == [.wake])
        #expect(life.loop == .awake)
    }

    @Test func botheringHimWhileAsleepWakesHimAndMakesHimLively() {
        var life = Life(at: time(10))
        _ = life.tick(at: time(10, 1), mac: away, calendar: calendar, dice: rolls(0.5))
        #expect(life.hover(at: time(10, 2), dice: rolls(0.5)) == [.wake, .bothered])
        #expect(life.loop == .awake)
        #expect(life.isLively(at: time(10, 3)))
        #expect(!life.isLively(at: time(10, 4)))
    }

    @Test func aClickMakesHimJumpPerkUpOrNowAndThenBackflip() {
        var life = Life(at: time(10))
        #expect(life.click(at: time(10, 1), dice: rolls(0.2)) == [.jump])
        #expect(life.click(at: time(10, 1), dice: rolls(0.6)) == [.perk])
        #expect(life.click(at: time(10, 1), dice: rolls(0.9)) == [.backflip])
    }

    @Test func aClickWhileAsleepOpensOneEyeAndHeSleepsOn() {
        var life = Life(at: time(22))
        _ = life.tick(at: time(22, 1), mac: away, calendar: calendar, dice: rolls(0.5))
        #expect(life.click(at: time(22, 2), dice: rolls(0.2)) == [.oneEye])
        #expect(life.loop == .asleep)
        #expect(!life.isLively(at: time(22, 2)))
    }

    @Test func aClickWhileOneEyeIsOpenWakesHimDrowsy() {
        var life = Life(at: time(22))
        _ = life.tick(at: time(22, 1), mac: away, calendar: calendar, dice: rolls(0.5))
        #expect(life.clickWhileOneEyeOpen(at: time(22, 2), dice: rolls(0.5)) == [.wake])
        #expect(life.loop == .resting)
        #expect(!life.isLively(at: time(22, 2)))
    }

    @Test func awakeHeShapesEveryFewMinutes() {
        var life = Life(at: time(10))
        #expect(!life.tick(at: time(10, 1), mac: calm, calendar: calendar, dice: rolls(0.5)).contains(.shaping))
        #expect(life.tick(at: time(10, 2), mac: calm, calendar: calendar, dice: rolls(0.5)) == [.shaping])
        #expect(!life.tick(at: time(10, 2).addingTimeInterval(30), mac: calm, calendar: calendar, dice: rolls(0.5)).contains(.shaping))
        #expect(life.nextShaping == time(10, 5))
    }

    @Test func comingBackHeDoesntShapeStraightAway() {
        var life = Life(at: time(10))
        _ = life.tick(at: time(10, 1), mac: away, calendar: calendar, dice: rolls(0.5))
        #expect(life.tick(at: time(10, 20), mac: calm, calendar: calendar, dice: rolls(0.5)) == [.wake])
        #expect(!life.tick(at: time(10, 20).addingTimeInterval(15), mac: calm, calendar: calendar, dice: rolls(0.5)).contains(.shaping))
    }

    @Test func asleepHeDoesntShape() {
        var life = Life(at: time(21))
        _ = life.tick(at: time(21, 4), mac: calm, calendar: calendar, dice: rolls(0.5))
        #expect(life.tick(at: time(21, 30), mac: calm, calendar: calendar, dice: rolls(0.5)) == [.fallAsleep])
        #expect(life.tick(at: time(21, 31), mac: calm, calendar: calendar, dice: rolls(0.5)).isEmpty)
        #expect(life.nextShaping > time(21, 31))
    }

    @Test func putInALoopHeStaysThereAWhile() {
        var life = Life(at: time(10))
        life.enter(.asleep, at: time(10, 1), dice: rolls(0.5))
        #expect(life.loop == .asleep)
        #expect(life.click(at: time(10, 2), dice: rolls(0.2)) == [.oneEye])
        #expect(life.tick(at: time(10, 3), mac: calm, calendar: calendar, dice: rolls(0.5)).isEmpty)
        #expect(life.loop == .asleep)
    }

    @Test func aClickNeverRepeatsTheReactionBefore() {
        var life = Life(at: time(10))
        #expect(life.click(at: time(10, 1), dice: rolls(0.2)) == [.jump])
        #expect(life.click(at: time(10, 1), dice: rolls(0.2)) == [.perk])
        #expect(life.click(at: time(10, 1), dice: rolls(0.2)) == [.jump])
        #expect(life.click(at: time(10, 1), dice: rolls(0.99)) == [.backflip])
        #expect(life.click(at: time(10, 1), dice: rolls(0.99)) == [.perk])
    }

    @Test func beingLivelyBringsTheNextMoveCloser() {
        var lively = Life(at: time(10))
        _ = lively.hover(at: time(10, 1), dice: rolls(0.5))
        #expect(lively.nextMove <= time(10, 1).addingTimeInterval(30))
        var calmLife = Life(at: time(10))
        _ = calmLife.tick(at: time(10, 1), mac: calm, calendar: calendar, dice: rolls(0.5))
        #expect(calmLife.nextMove >= time(10, 1).addingTimeInterval(120))
    }

    @Test func aBusyMacFlustersHimUntilItCalmsDown() {
        var life = Life(at: time(10))
        _ = life.tick(at: time(10, 1), mac: MacState(busy: true), calendar: calendar, dice: rolls(0.5))
        #expect(life.loop == .flustered)
        _ = life.tick(at: time(10, 2), mac: calm, calendar: calendar, dice: rolls(0.5))
        #expect(life.loop == .awake)
    }

    @Test func aLowBatteryMakesHimDroop() {
        var life = Life(at: time(10))
        _ = life.tick(at: time(10, 1), mac: MacState(drained: true), calendar: calendar, dice: rolls(0.5))
        #expect(life.loop == .droopy)
    }

    @Test func heGlancesAtAnAppSwitchNowAndThenWhenAwake() {
        var life = Life(at: time(10))
        #expect(life.appSwitched(dice: rolls(0.1)) == [.glanceLeft])
        #expect(life.appSwitched(dice: rolls(0.9)).isEmpty)
        _ = life.tick(at: time(10, 2), mac: away, calendar: calendar, dice: rolls(0.5))
        #expect(life.appSwitched(dice: rolls(0.1)).isEmpty)
    }

    @Test func typingWhileHeSleepsOpensOneEye() {
        var life = Life(at: time(10))
        _ = life.tick(at: time(10, 1), mac: away, calendar: calendar, dice: rolls(0.5))
        #expect(life.typingResumed(dice: rolls(0.5)) == [.oneEye])
    }

    /// Awake, then resting, then at the end of resting a roll of 0.5: below
    /// the evening's chance of falling asleep, above the morning's.
    @Test func heFallsAsleepMoreEasilyInTheEvening() {
        for (hour, expected) in [(10, [Move]()), (21, [Move.fallAsleep])] {
            var life = Life(at: time(hour))
            _ = life.tick(at: time(hour, 4), mac: calm, calendar: calendar, dice: rolls(0.5))
            #expect(life.loop == .resting)
            #expect(life.tick(at: time(hour, 30), mac: calm, calendar: calendar, dice: rolls(0.5)) == expected)
        }
    }

    @Test func asleepHeOpensOneEyeOrRollsOnHisBack() {
        for (roll, expected, loop) in [(0.2, Move.oneEye, Loop.asleep), (0.8, Move.rollBack, Loop.back)] {
            var life = Life(at: time(21))
            _ = life.tick(at: time(21, 4), mac: calm, calendar: calendar, dice: rolls(0.5))
            _ = life.tick(at: time(21, 30), mac: calm, calendar: calendar, dice: rolls(0.5))
            #expect(life.loop == .asleep)
            #expect(life.tick(at: time(21, 35), mac: calm, calendar: calendar, dice: rolls(roll)) == [expected])
            #expect(life.loop == loop)
        }
    }
}
