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

    init(_ lanes: [Double], turn: Int, gold: Double) {
        exit = Double(turn*60 + 50)
        safeX = lanes[turn]
        goldX = gold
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
    // The animal swims across the course, leaving a clear passage down the
    // blue wake. Its last tail position is measured at the board's waterline.
    let species: Int
    var crossing: Double { first + 5 }
    var direction: Double { from > 0 ? -1 : 1 }
    var length: Double { species == 0 ? 16 : 18 }
    var tail: Double { x(at:crossing) + direction * 4 }
    func center(at distance: Double) -> Double {
        tail + direction * (length/2 + (distance-crossing)*0.29)
    }

    // Upper silhouette in the same 1254 x 404 sprite space as Camera.giant.
    // Sample the highest part under the board, allowing a clean jump over a low tail.
    private static let outlines: [[Double]] = [
        [196,185,172,159,147,131,111,99,98,100,114,134,148,137,111,73,40,19,13,13],
        [16,24,65,133,160,158,139,119,104,97,93,93,94,101,108,109,109,111,114,118]
    ]
    static let waterline = 211.0
    func touches(_ x: Double, altitude: Double) -> Bool {
        let along = (x-tail)*direction
        guard along > -0.36 && along < length+0.36 else { return false }
        let outline = Self.outlines[species]
        let scale = Double(outline.count)/length
        let start = max(0,Int((along-0.36)*scale))
        let end = min(outline.count-1,Int((along+0.36)*scale))
        let height = (Self.waterline - outline[start...end].min()!) * length/1254
        return altitude < height
    }

    init(_ lanes: [Double], turn: Int, polar: Bool) {
        first = Double(turn*60 + 50)
        species = (Int(first/500) + (polar ? 1 : 0)) % 2
        from = lanes[turn]
        to = lanes[turn+1]
    }

}

extension Level {
    // The old coast bends at turn eight. Other courses branch at turn ten.
    private static let routes: [[Fork]] = allCases.map { level in
        let turns = level == .coast ? [2,8,18] : [2,10,18]
        return zip(turns,level.world.gold).map { Fork(level.world.lanes, turn:$0, gold:$1) }
    }
    private static let swells: [[Wake]] = allCases.map { level in
        [5,13,21].map { Wake(level.world.lanes, turn:$0, polar:level.isPolar) }
    }
    var forks: [Fork] { Self.routes[rawValue-1] }
    var wakes: [Wake] { Self.swells[rawValue-1] }
}

extension Voyage {
    static let shortcutBonus = 12
    static let wakeInterval = 12
    static let wakeBonus = 2
    static let landingRadius = 3.5
    static let landingWidth = 1.25

    var forks: [Fork] { level.forks }
    var wakes: [Wake] { level.wakes }
    var upcomingFork: Fork? {
        forks.first { distance >= $0.exit - 72 && distance < $0.exit }
    }
    var activeWake: Wake? {
        wakes.first { distance >= $0.start && distance < $0.end }
    }
    var animalWarning: Wake? {
        guard !finished else { return nil }
        return wakes.first { wave in
            let ahead = wave.crossing-distance
            return ahead > 0 && ahead <= min(60,speed*1.65) && wave.touches(x,altitude:0)
        }
    }
    var ridingWake: Bool {
        guard !finished, altitude == 0, vertical == 0, let wake = activeWake else { return false }
        return abs(x-wake.x(at:distance)) <= wakeWidth
    }
    var wakeAmber: Int { Int(wakeMetres) / Self.wakeInterval * wakeReward }
    var shortcutAmber: Int { shortcuts * shortcutReward }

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
                guard abs(x-mark.x) <= aimWidth && ahead >= range - 1.5 else { return nil }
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
            if pad.kind == .current && abs(x-pad.x) <= aimWidth {
                perfectLandings += 1
                earned += 2 * rig.rank(.charm)
                perfectFlash = 1.3
                boost = 1
                events.append(.perfect)
                return
            }
            i += 1
        }
    }
}
