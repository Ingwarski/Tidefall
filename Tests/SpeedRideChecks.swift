import Foundation

extension Checks {
    // Check the path between consecutive jumps, including optional coin
    // arcs. A full run down the safe lane can miss a trap at a side reef.
    static func jumpSpacing(variant: Int) {
        // Longest carry with the lowest clearance: fast hull and wax,
        // no springs. Start at the very end of the advertised jump window.
        var gear = Journal()
        gear.rig = Array(repeating:4,count:Gear.allCases.count)
        gear.rig[Gear.springs.rawValue] = 0
        let speed = 38.0, lastCue = speed*0.20
        let dt = 1.0/120
        var count = 0
        for level in Level.allCases {
            let targets = Voyage(level:level,variant:variant).marks.filter {
                $0.kind == .reef || $0.kind == .shelf || ($0.kind == .coin && $0.coinIndex == 2)
            }
            for mark in targets {
                guard let next = targets.first(where: { $0.z > mark.z }) else { continue }
                var v = Voyage(level:level)
                v.launch(1,gear:gear,variant:variant)
                v.vertical = 0
                v.speed = speed
                v.perfectFlash = 1.3
                v.distance = mark.z - lastCue - 0.001
                v.passed = v.marks.prefix { $0.z <= v.distance }.count
                v.x = min(Voyage.width,max(-Voyage.width,mark.x))
                v.steer(v.x)
                let pair = "\(level.title) layout \(variant) \(mark.kind) at \(mark.z) to \(next.z)"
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
        print("PASS layout",variant,count,"late takeoffs at 38 m/s plus a perfect landing boost")
    }

    // Full throttle, with an 18-frame reaction time at 60 Hz. Only the
    // displayed barrier or shortcut cue can schedule a jump. No distance presets.
    @MainActor static func speedRides(_ defaults: UserDefaults) {
        for variant in CourseLayout.variants {
            jumpSpacing(variant:variant)
            for level in Level.allCases {
                for gold in [false,true] {
                    fullSpeed(level,variant:variant,gold:gold,holdCap:false,defaults:defaults)
                    fullSpeed(level,variant:variant,gold:gold,holdCap:true,defaults:defaults)
                }
            }
        }
    }

    @MainActor private static func fullSpeed(_ level: Level, variant: Int, gold: Bool, holdCap: Bool, defaults: UserDefaults) {
        let game = Session(store:defaults,audible:false,drawCourse:{ _ in variant })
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

        precondition(game.ride.variant == variant)
        var held: SurfKey?
        var jumpAt: Int?
        var jumps = 0
        var peak = 0.0
        // A clear line must work for every draw of the two disaster strikes.
        // Steering below depends only on currents, wakes and gold gates.
        let impacts = DisasterStrike.layouts(level).flatMap { $0 }.sorted { $0.z < $1.z }
        var checked = 0
        while game.screen == .riding && frame < 60*90 {
            // Stress the fastest approach separately from the unmodified
            // keyboard run. Restore water drag losses but keep all boosts.
            if holdCap { game.ride.speed = 38 }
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
            while checked < impacts.count && impacts[checked].z <= game.ride.distance {
                let impact = impacts[checked]
                // Even three 120 Hz steps at full fin speed (18.8 m/s)
                // cover less than 0.48 m laterally within this 60 Hz frame.
                precondition(abs(ride.x-impact.x) >= impact.radius + 0.48,
                             "\(level) layout \(variant) at \(impact.z) m, x \(ride.x) vs \(impact.x)")
                checked += 1
            }
        }
        let ride = game.ride
        let details = "\(level.title) layout \(variant), gold \(gold), hold cap \(holdCap) at \(ride.distance) m, peak \(peak) m/s, cleared \(ride.shelvesCleared)/\(level.barrierCount), crash \(String(describing:ride.crash))"
        precondition(game.screen == .logbook && ride.arrived && ride.crash == nil,details)
        precondition(checked == impacts.count,details)
        precondition(peak == 38 && ride.wakeMetres > 0,details)
        precondition(ride.shortcuts == (gold ? 3 : 0),details)
        precondition(jumps == level.barrierCount + ride.shortcuts && ride.shelvesCleared == level.barrierCount,details)
        print("PASS",level.title,"layout",variant,holdCap ? "held" : "reached","38 m/s with 0.30 s reaction delay,",ride.shelvesCleared,"barriers,",ride.shortcuts,"shortcuts,",checked/2,"strike pairs")
    }
}
