import Foundation

extension Checks {
    // Check the path between consecutive jumps, including optional coin
    // arcs. A full run down the safe lane can miss a trap at a side reef.
    static func jumpSpacing() {
        // Longest carry with the lowest clearance: fast hull and wax,
        // no springs. Start at the very end of the advertised jump window.
        var gear = Journal()
        gear.rig = Array(repeating:4,count:Gear.allCases.count)
        gear.rig[Gear.springs.rawValue] = 0
        let speed = 38.0, lastCue = speed*0.20
        let dt = 1.0/120
        var count = 0
        for level in Level.allCases {
            let targets = Voyage(level:level).marks.filter {
                $0.kind == .reef || $0.kind == .shelf || ($0.kind == .coin && $0.coinIndex == 2)
            }
            for mark in targets {
                guard let next = targets.first(where: { $0.z > mark.z }) else { continue }
                var v = Voyage(level:level)
                v.launch(1,gear:gear)
                v.vertical = 0
                v.speed = speed
                v.perfectFlash = 1.3
                v.distance = mark.z - lastCue - 0.001
                v.passed = v.marks.prefix { $0.z <= v.distance }.count
                v.x = min(Voyage.width,max(-Voyage.width,mark.x))
                v.steer(v.x)
                let pair = "\(level.title) \(mark.kind) at \(mark.z) to \(next.z)"
                precondition(v.jumpWindow || v.coinCue(gear:gear)?.takeoff == true,pair)
                precondition(v.jump())
                let wave = v.wakes.first { $0.crossing > mark.z && $0.crossing < next.z }
                while v.jumping && !v.finished {
                    if let wave, v.distance >= mark.z { v.steer(wave.from) }
                    // Keep a clear outside line when the warning says Clear.
                    // Otherwise follow the dodge arrow after crossing the jump plane.
                    if let block = v.strikeWarning, v.distance >= mark.z, !v.onShortcut, block.hits(v.x) {
                        v.steer(block.channel)
                    }
                    _ = v.step(dt,gear:gear)
                }
                precondition(!v.finished && v.distance > mark.z,pair)
                if v.forks.contains(where: { $0.rockZ == mark.z && $0.goldX == mark.x }) {
                    precondition(v.shortcuts == 1,pair)
                }
                // Even another perfect landing must leave 300 ms before
                // the last cue. Reserve the full boost for the reaction.
                let remaining = next.z - v.distance
                precondition(remaining >= lastCue + 0.30*(speed+4.5),"\(pair) only \(remaining) m left")
                count += 1
            }
        }
        print("PASS",count,"late takeoffs at 38 m/s plus a perfect landing boost")
    }

    // Full throttle, with an 18-frame reaction time at 60 Hz. Only the
    // displayed barrier or shortcut cue can schedule a jump. No distance presets.
    @MainActor static func speedRides(_ defaults: UserDefaults) {
        jumpSpacing()
        for level in Level.allCases {
            fullSpeed(level, gold:false, defaults:defaults)
            fullSpeed(level, gold:true, defaults:defaults)
        }
    }

    @MainActor private static func fullSpeed(_ level: Level, gold: Bool, defaults: UserDefaults) {
        let game = Session(store:defaults,audible:false)
        game.book = Journal()
        game.book.rig = Array(repeating:4,count:Gear.allCases.count)
        game.select(level)
        var frame = 0
        func tick() {
            frame += 1
            game.advance(to:10 + Double(frame)/60)
        }
        tick()
        game.key(.space,down:true)
        for _ in 0..<66 { tick() }
        precondition(game.tension == 1, "\(level.title) failed to reach full launch charge")
        game.key(.space,down:false)

        var held: SurfKey?
        var jumpAt: Int?
        var jumps = 0
        var peak = 0.0
        while game.screen == .riding && frame < 60*90 {
            let ride = game.ride
            peak = max(peak,ride.speed)
            let next = ride.marks[ride.passed...].first { $0.kind == .current }
            var target = ride.activeWake?.x(at:ride.distance+5) ?? next?.x ?? ride.x
            if gold, let fork = ride.upcomingFork, fork.exit == next?.z { target = fork.goldX }
            let dx = target - ride.x
            let key: SurfKey? = abs(dx) < 0.4 ? nil : (dx < 0 ? .left : .right)
            if key != held {
                if let held { game.key(held,down:false) }
                if let key { game.key(key,down:true) }
                held = key
            }

            if jumpAt == nil && (ride.shelfAhead || (gold && ride.shortcutJump)) { jumpAt = frame+18 }
            if jumpAt == frame {
                game.key(.space,down:true)
                game.key(.space,down:false)
                precondition(game.ride.jumping, "\(level.title) rejected jump \(jumps+1) at \(ride.distance) m")
                jumps += 1
                jumpAt = nil
            }
            tick()
        }
        let ride = game.ride
        let details = "\(level.title) at \(ride.distance) m, peak \(peak) m/s, cleared \(ride.shelvesCleared)/\(level.barrierCount), crash \(String(describing:ride.crash))"
        precondition(game.screen == .logbook && ride.arrived && ride.crash == nil,details)
        precondition(peak == 38 && ride.wakeMetres > 0,details)
        precondition(ride.shortcuts == (gold ? 3 : 0),details)
        precondition(jumps == level.barrierCount + ride.shortcuts && ride.shelvesCleared == level.barrierCount,details)
        print("PASS",level.title,"at 38 m/s with 0.30 s reaction delay,",ride.shelvesCleared,"barriers,",ride.shortcuts,"shortcuts")
    }
}
