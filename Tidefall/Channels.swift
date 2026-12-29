import Foundation

extension Level {
    static let coastLanes: [Double] = [0, -4, 3, 5, -2, -5, 1, 5, 0, -4, 2, 5, -3, 0, 4, -4, -1, 5, 2, -5, 0, 4, -3, 3, 0]
    static let iceLanes: [Double] = [0, 4, 1, -4, -4, 2, 5, -2, -5, 1, 5, 0, 0,
                               -5, -2, 5, 2, -5, 0, 4, 4, -2, -5, 1, 0]
}

// A fork replaces one ordinary slalom turn. Both channels meet at the same
// downstream current. The gold channel cuts across the inside of the bend.
struct Fork {
    let exit, safeX, goldX: Double
    var rockZ: Double { exit - 20 }
    var entrance: Double { exit - 54 }
    static let radius = 2.25

    private init(_ lanes: [Double], turn: Int, gold: Double) {
        exit = Double(turn*60 + 50)
        safeX = lanes[turn]
        goldX = gold
    }
    static let coast = [(2,-4.75), (8,5.35), (18,-5.4)].map {
        Fork(Level.coastLanes, turn:$0.0, gold:$0.1)
    }
    static let ice = [(2,6.0), (10,-3.4), (18,-5.2)].map {
        Fork(Level.iceLanes, turn:$0.0, gold:$0.1)
    }
}

// A wake follows the animal's path between two consecutive currents. Rendering,
// steering hints and the submerged board all sample the same line in world space.
struct Wake {
    let first, from, to: Double
    var start: Double { first - 12 }
    var end: Double { first + 66 }
    static let halfWidth = 1.85
    func x(at z: Double) -> Double {
        let t = min(1, max(0, (z-first)/55))
        return from + (to-from)*t*t*(3-2*t)
    }
    private init(_ lanes: [Double], turn: Int) {
        first = Double(turn*60 + 50)
        from = lanes[turn]
        to = lanes[turn+1]
    }
    static let coast = [5,13,21].map { Wake(Level.coastLanes, turn:$0) }
    static let ice = [5,13,21].map { Wake(Level.iceLanes, turn:$0) }
}

extension Voyage {
    static let shortcutBonus = 12
    static let wakeInterval = 12
    static let wakeBonus = 2
    static let landingRadius = 3.5
    static let landingWidth = 1.25

    var forks: [Fork] { level == .ice ? Fork.ice : Fork.coast }
    var wakes: [Wake] { level == .ice ? Wake.ice : Wake.coast }
    var upcomingFork: Fork? {
        forks.first { distance >= $0.exit - 72 && distance < $0.exit }
    }
    var activeWake: Wake? {
        wakes.first { distance >= $0.start && distance < $0.end }
    }
    var ridingWake: Bool {
        guard !finished, altitude == 0, vertical == 0, let wake = activeWake else { return false }
        return abs(x-wake.x(at:distance)) <= Wake.halfWidth
    }
    var wakeAmber: Int { Int(wakeMetres) / Self.wakeInterval * Self.wakeBonus }
    var shortcutAmber: Int { shortcuts * Self.shortcutBonus }

    // The shortcut compresses 20 metres of course into 14 metres of travel,
    // without teleporting the rider or skipping any intervening pickups.
    var forwardSpeed: Double {
        guard !finished else { return 0 }
        let burst = 4.5 * min(1, perfectFlash)
        return (speed + burst) * (onShortcut ? 20.0/14 : 1)
    }

    var shortcutJump: Bool {
        guard !finished, altitude == 0, vertical == 0, speed > 4.6,
              let fork = upcomingFork, abs(x-fork.goldX) < Fork.radius else { return false }
        let ahead = fork.rockZ - distance
        return ahead >= 0.2*speed && ahead <= 0.65*(speed-1)
    }

    // The 1.05 second jump loses speed on takeoff and in the air. Give a
    // little lead time to press the key, aiming at the near edge of the pad.
    enum LandingCue { case prepare, jump }
    var perfectCue: Bool { landingCue == .jump }
    var landingCue: LandingCue? {
        guard !finished, altitude == 0, vertical == 0, speed > 8, !onShortcut else { return nil }
        let range = (speed - 1.25) * 1.05
        for mark in marks[passed...] {
            let ahead = mark.z-distance
            if ahead > range + Self.landingRadius + speed*0.65 { break }
            if mark.kind == .shelf || mark.kind == .coin { return nil }
            if mark.kind == .current {
                guard abs(x-mark.x) <= Self.landingWidth && ahead >= range - 1.5 else { return nil }
                return ahead <= range + Self.landingRadius ? .jump : .prepare
            }
        }
        return nil
    }

    // A touchdown can be just before OR just after crossing the boost plane.
    // Inspect the nearest marks in both directions, including consumed pads.
    mutating func checkLanding(_ events: inout [Signal]) {
        let route = marks
        var i = passed
        while i > 0 && route[i-1].z >= distance - Self.landingRadius { i -= 1 }
        while i < route.count, route[i].z <= distance + Self.landingRadius {
            let pad = route[i]
            if pad.kind == .current && abs(x-pad.x) <= Self.landingWidth {
                perfectLandings += 1
                perfectFlash = 1.3
                boost = 1
                events.append(.perfect)
                return
            }
            i += 1
        }
    }
}
