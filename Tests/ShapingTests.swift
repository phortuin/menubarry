import CoreGraphics
import Testing

/// A seeded generator, so each roll can be repeated.
struct SplitMix: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

struct ShapingTests {
    let rolls: [Shaped] = (1...500).map { seed in
        var rng = SplitMix(state: UInt64(seed))
        return shape(using: &rng)
    }

    /// Where the closed outline crosses the vertical line at `x`, or the
    /// horizontal one at `y`.
    func cuts(_ ps: [CGPoint], x: Double? = nil, y: Double? = nil) -> [Double] {
        ps.indices.compactMap { i in
            let p = ps[i], q = ps[(i + 1) % ps.count]
            if let x {
                guard (p.x - x) * (q.x - x) <= 0, p.x != q.x else { return nil }
                return p.y + (x - p.x) / (q.x - p.x) * (q.y - p.y)
            }
            guard let y, (p.y - y) * (q.y - y) <= 0, p.y != q.y else { return nil }
            return p.x + (y - p.y) / (q.y - p.y) * (q.x - p.x)
        }
    }

    @Test func everyShapeHasHisSixteenPointsAndNeverCrossesItself() {
        func side(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Double {
            (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        }
        for shape in rolls {
            let ps = shape.outline
            #expect(ps.count == 16)
            for i in 0..<16 {
                for j in stride(from: i + 2, to: 16, by: 1) where !(i == 0 && j == 15) {
                    let a = ps[i], b = ps[(i + 1) % 16], c = ps[j], d = ps[(j + 1) % 16]
                    #expect(!(side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0))
                }
            }
        }
    }

    /// His lump's area is 293.8 square points; a shape is about the same.
    @Test func everyShapeIsAboutHisOwnSizeAndFitsTheBar() {
        for shape in rolls {
            let ps = shape.outline
            let area = abs(ps.indices.reduce(0) { $0 + ps[$1].x * ps[($1 + 1) % 16].y - ps[($1 + 1) % 16].x * ps[$1].y }) / 2
            #expect(abs(area - 293.8) < 1.5)
            #expect(ps.map(\.y).max()! == 0.3)
            #expect(ps.map(\.y).max()! - ps.map(\.y).min()! <= 18.5 + 1e-9)
        }
    }

    /// An eye is 4.3 points across; each needs that much shape around it.
    @Test func hisEyesStayInsideTheShape() {
        var tight = 0
        for shape in rolls {
            for x in [shape.eyes.x - shape.spacing, shape.eyes.x + shape.spacing] {
                let ys = cuts(shape.outline, x: x), xs = cuts(shape.outline, y: shape.eyes.y)
                let roomy = ys.contains { $0 < shape.eyes.y - 2.6 } && ys.contains { $0 > shape.eyes.y + 2.6 }
                    && xs.contains { $0 < x - 2.6 } && xs.contains { $0 > x + 2.6 }
                if !roomy {
                    tight += 1
                }
            }
        }
        #expect(tight == 0)
    }

    @Test func roundEyesAreSetCloseOrWideAndAllSpacingsHappen() {
        let round = rolls.filter { $0.holding == .round }
        #expect(!round.isEmpty)
        #expect(round.allSatisfy { $0.spacing < 3 || $0.spacing > 3.8 })
        #expect(rolls.contains { $0.spacing < 3 })
        #expect(rolls.contains { $0.spacing > 5 })
    }

    @Test func heStrainsInEveryShapeAndIsPleasedOnlyAtTheEnd() {
        let plays = (0..<60).map { _ in Move.shaping.script }
        var counts = Set<Int>()
        for play in plays {
            let shapes = (play.frames.count - 6) / 4
            counts.insert(shapes)
            let strained = play.frames[2..<(play.frames.count - 4)]
            #expect(strained.allSatisfy { [.round, .wide, .squeeze].contains($0.left) })
            #expect([.happy, .relax].contains(play.frames[play.frames.count - 3].left))
            #expect(play.frames.last!.left == .round)
            #expect(play.times.first == 0 && play.times.last == 1)
            #expect(zip(play.times, play.times.dropFirst()).allSatisfy { $0 < $1 })
        }
        #expect(counts == [1, 2, 3])
    }
}
