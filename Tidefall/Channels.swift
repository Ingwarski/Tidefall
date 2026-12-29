import Foundation

extension Level {
    static let coastLanes: [Double] = [0, -4, 3, 5, -2, -5, 1, 5, 0, -4, 2, 5, -3, 0, 4, -4, -1, -4, 2, -5, 0, 4, -3, 3, 0]
    static let iceLanes: [Double] = [0, 4, 1, -4, -4, 2, 5, -2, -5, 1, 5, 0, 0,
                               -5, -2, 5, 2, -5, 0, 4, 4, -2, -5, 1, 0]
}

// A fork replaces one ordinary slalom turn. Both channels meet at the same
// downstream current. The gold channel cuts across the inside of the bend.
struct Fork {
    let exit, safeX, goldX: Double
    // Place the rock in the same jump slot as the other turns. Spread
    // the six-metre shortcut over the longer channel that follows it.
    static let length = 35.0
    static let saving = 6.0
    var rockZ: Double { exit - Self.length }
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
    let clearance: Double
    var crossing: Double { first + 2 }
    var direction: Double { from > 0 ? -1 : 1 }
    var name: String { ["Whale","Octopus","Crocodile"][species] }
    var length: Double { [20.0,17,12][species] }
    var waterline: Double { [357.0,346,300][species] }
    static let boardRadius = 0.36
    var tail: Double { x(at:crossing) + direction * (clearance + Self.boardRadius) }
    // Glide forward alongside the rider before dropping behind. The animal
    // and board reach the same depth exactly at the collision plane.
    func depth(at distance: Double) -> Double {
        let ahead = crossing-distance
        // Keep the animal behind the approach reefs while they can still
        // be hit. Its forward motion peaks as the surfer draws alongside.
        // The closest ice floe is 3 m upstream. Leave a small margin.
        let lead = 2.8
        if ahead > 0 { return ahead - lead*(1-exp(-0.68*ahead/lead)) }
        return ahead*0.32
    }
    func center(at distance: Double) -> Double {
        let ahead = crossing-distance
        let swing = 0.46*sin(ahead*0.35)*min(1,abs(ahead)/8)
        let sweep = max(0,ahead-12)
        let move = 0.27*sweep*sweep/(sweep+10) + 0.055*ahead
        return tail + direction * (length/2 - move + swing)
    }

    func obscuresWake(x: Double, at z: Double) -> Bool {
        (x-tail)*direction + Self.boardRadius > max(0,z-crossing)*0.56
    }

    // Height above the waterline in 32 bins from tail to nose on the 1254 px atlas.
    // Sample the highest part under the board, allowing a clean jump over a low tail.
    private static let outlines: [[Double]] = [
        [337,337,319,306,276,255,256,250,132,151,169,184,197,207,216,224,230,233,233,232,228,224,229,234,231,229,229,241,245,244,246,230],
        [119,141,141,287,313,322,325,320,295,187,203,206,205,190,163,149,151,171,198,274,282,288,287,296,298,297,291,277,255,223,168,80],
        [152,141,121,106,96,93,94,98,106,115,128,141,151,159,162,162,160,153,149,155,171,184,187,212,215,226,227,214,223,244,250,244]
    ]
    func touches(_ x: Double, altitude: Double) -> Bool {
        let along = (x-tail)*direction
        guard along > -Self.boardRadius && along < length+Self.boardRadius else { return false }
        let outline = Self.outlines[species]
        let scale = Double(outline.count)/length
        let start = max(0,Int((along-Self.boardRadius)*scale))
        let end = min(outline.count-1,Int((along+Self.boardRadius)*scale))
        let height = outline[start...end].max()! * length/1254
        return altitude < height
    }

    init(_ level: Level, turn: Int) {
        let lanes = level.world.lanes
        clearance = 1.54 - Double(level.rawValue-1)*0.04
        first = Double(turn*60 + 50)
        species = (Int(first/500) + level.rawValue - 1) % 3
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
        // Give the Aqueduct wall its own approach. The crocodile
        // pass follows the wall at 952 m, clear of the landing.
        let middle = level == .ruins ? 15 : 13
        return [5,middle,21].map { Wake(level,turn:$0) }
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
        if wake.obscuresWake(x:x,at:distance) { return false }
        return abs(x-wake.x(at:distance)) <= wakeWidth
    }
    var wakeAmber: Int { Int(wakeMetres) / Self.wakeInterval * wakeReward }
    var shortcutAmber: Int { shortcuts * shortcutReward }

    // Compress the gold channel without skipping intervening pickups.
    var forwardSpeed: Double {
        guard !finished else { return 0 }
        let burst = 4.5 * min(1, max(perfectFlash,burstTime))
        return (speed + burst) * (onShortcut ? Fork.length/(Fork.length-Fork.saving) : 1)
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
