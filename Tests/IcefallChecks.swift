import Foundation

extension Checks {
    @MainActor static func icefallChecks(_ defaults: UserDefaults) {
        for level in Level.allCases {
            let layouts = DisasterStrike.layouts(level)
            precondition(!layouts.isEmpty && layouts[0].map(\.z) == [1188,1248],level.title)
            var timings = Set<[Double]>()
            for (pattern,layout) in layouts.enumerated() {
                var ride = Voyage(level:level)
                ride.launch(1,gear:Journal(),pattern:pattern,variant:0)
                precondition(ride.strikes == layout,level.title)
                let pads = checkLayout(ride)
                // Inspect every lateral placement, but drive each timing pair just once.
                if timings.insert(layout.map(\.z)).inserted { dodgeStrikes(ride,pads:pads) }
                if pattern == 0 {
                    for strike in layout { strikeContacts(ride,strike) }
                }
            }
            precondition(timings.count > 1,level.title)
            strikeRetries(level,defaults:defaults)
        }
        print("PASS randomized glacier, tsunami and lava strikes, 300 ms dodges, warning and splash sounds, edge carves, jump hits, single banking and retries")
    }

    // Keep the actual launch pattern while isolating a section of the course.
    private static func approachStrike(_ source: Voyage, at z: Double, x: Double) -> Voyage {
        var ride = source
        ride.vertical = 0
        ride.altitude = 0
        ride.speed = 38
        ride.distance = z
        ride.passed = ride.marks.prefix { $0.z <= z }.count
        ride.x = x
        ride.steer(x)
        return ride
    }

    private static func strikeContacts(_ source: Voyage, _ strike: DisasterStrike) {
        let dt = 1.0/120
        let context = "\(source.level.title) at \(strike.z) m"
        // Judge a carve at the crossing, even if the board switches sides
        // of the boundary during the remaining fraction of the physics tick.
        for side in [-1.0,1.0] {
            for hit in [true,false] {
                let direction = hit ? side : -side
                let x = strike.x + side*strike.radius - direction*0.04
                for rate in [0.0,12.0] {
                    var ride = approachStrike(source,at:strike.z-0.05,x:x)
                    ride.lateral = direction*rate
                    if rate != 0 { ride.steer(x + direction*2) }
                    let signals = ride.step(dt,gear:source.rig)
                    precondition(ride.finished == hit && ride.strikeWarning == nil,context)
                    if hit {
                        precondition(ride.crash == strike.crash && ride.distance == strike.z,context)
                        precondition(strike.hits(ride.x),context)
                        precondition(signals == [.rock] && ride.forwardSpeed == 0,context)
                    } else {
                        precondition(ride.crash == nil && ride.distance > strike.z,context)
                    }
                }
            }
        }

        // Pattern zero leaves 19 m after the previous reef or shelf. Even
        // maximum springs cannot clear a strike at the apex of a jump.
        var high = Journal()
        high.rig[Gear.springs.rawValue] = 4
        var air = Voyage(level:source.level)
        air.launch(1,gear:high,pattern:0,variant:0)
        precondition(air.strikes == source.strikes,context)
        air = approachStrike(air,at:strike.z-19,x:strike.x)
        precondition(air.jump())
        for _ in 0..<90 where !air.finished { _ = air.step(dt,gear:high) }
        precondition(air.crash == strike.crash && air.distance == strike.z && air.altitude > 2.3,context)
    }

    private static func checkLayout(_ source: Voyage) -> [Mark] {
        let strikes = source.strikes
        let level = source.level
        let context = "\(level.title) \(strikes)"
        let expected: (Peril,Crash,Signal,Signal)
        switch level {
        case .ice, .frost: expected = (.glacier,.icefall,.fracture,.plunge)
        case .caldera, .comet: expected = (.eruption,.lava,.blast,.steam)
        default: expected = (.tsunami,.breaker,.surge,.plunge)
        }
        precondition(strikes.count == 2,context)
        precondition((1177...1189).contains(strikes[0].z) && (1237...1249).contains(strikes[1].z),context)
        precondition(strikes[1].z-strikes[0].z >= 57,context)
        let pads = source.marks.filter { $0.kind == .current && (1130...1250).contains($0.z) }
        precondition(pads.map(\.z) == [1130,1190,1250],context)
        for (index,strike) in strikes.enumerated() {
            precondition(strike.kind == expected.0 && strike.crash == expected.1,context)
            precondition(strike.warningSound == expected.2 && strike.impactSound == expected.3,context)
            precondition(strike.radius > 0 && abs(strike.x)+strike.radius < Voyage.width,context)
            precondition(strike.channel == pads[index+1].x && !strike.hits(strike.channel),context)
        }

        return pads
    }

    private static func dodgeStrikes(_ source: Voyage, pads: [Mark]) {
        let strikes = source.strikes
        let context = "\(source.level.title) \(strikes)"
        // Ride both warnings in one pass. Each can start before the previous
        // pad. Hold its line, wait 36 ticks, jump the reef or shelf and carve.
        var dodge = approachStrike(source,at:1120,x:pads[0].x)
        precondition(dodge.strikeWarning == nil,context)
        var reactAt: Int?
        var warnings = 0, splashes = 0
        for tick in 0..<600 {
            if tick == reactAt {
                precondition(dodge.distance >= pads[warnings-1].z && dodge.jump(),context)
                dodge.steer(pads[warnings].x)
                reactAt = nil
            }
            let prior = dodge.distance
            let signals = dodge.step(1.0/120,gear:source.rig)
            precondition(!dodge.finished && dodge.crash == nil && dodge.strikes == strikes,context)
            let visible = strikes.first { dodge.distance >= $0.z-56 && dodge.distance < $0.z }
            precondition(dodge.strikeWarning == visible,context)
            for signal in signals {
                switch signal {
                case .fracture, .surge, .blast:
                    precondition(warnings < 2 && signal == strikes[warnings].warningSound && reactAt == nil,context)
                    let plane = strikes[warnings].z-56
                    precondition(prior < plane && dodge.distance >= plane,context)
                    warnings += 1
                    reactAt = tick + 1 + 36
                case .plunge, .steam:
                    precondition(splashes < 2 && signal == strikes[splashes].impactSound,context)
                    let plane = strikes[splashes].z-6
                    precondition(prior < plane && dodge.distance >= plane,context)
                    splashes += 1
                default: break
                }
            }
            if dodge.distance >= pads[2].z { break }
        }
        precondition(warnings == 2 && splashes == 2 && dodge.chain == 3,context)
    }

    @MainActor private static func strikeRetries(_ level: Level, defaults: UserDefaults) {
        var game = Session(store:defaults,audible:false)
        game.book = Journal()
        game.select(level)
        var previous = [DisasterStrike]()
        var frame = 0
        func tick() {
            frame += 1
            game.advance(to:10 + Double(frame)/60)
        }
        tick()
        for attempt in 0..<8 {
            // The next pattern must also change across a relaunch.
            if attempt == 4 {
                game = Session(store:defaults,audible:false)
                game.select(level)
                tick()
            }
            game.accessibleLaunch()
            let launch = game.ride
            let strikes = launch.strikes
            let context = "\(level.title) retry \(attempt) \(strikes)"
            for (a,b) in zip(previous,strikes) {
                precondition(abs(a.x-b.x) >= 0.55 && abs(a.z-b.z) >= 3,context)
            }
            previous = strikes
            dodgeStrikes(launch,pads:checkLayout(launch))
            tick()
            game.pause()
            tick()
            precondition(game.screen == .paused && game.ride.strikes == strikes,context)
            game.resume()
            tick()
            tick()
            precondition(game.screen == .riding && game.ride.strikes == strikes,context)

            // Use the same launch ticket and pattern, alternating the two
            // centers. Banking must precede the short visual aftermath.
            let strike = strikes[attempt % 2]
            let before = game.book.bank
            game.ride = approachStrike(launch,at:strike.z-0.05,x:strike.x)
            tick()
            let hit = game.ride, saved = game.book
            precondition(game.screen == .logbook && hit.crash == strike.crash && !game.canAdvance,context)
            precondition(hit.distance == strike.z && hit.impactSpeed > 37 && hit.speed == 0,context)
            precondition(hit.animatingCrash && hit.crashTime == 0 && hit.strikeWarning == nil,context)
            precondition(hit.haul > 0 && saved.bank == before + hit.haul && Journal.load(defaults) == saved,context)
            game.bankRun()
            for elapsed in 1...90 {
                tick()
                let v = game.ride
                precondition(v.time == hit.time && v.distance == hit.distance && v.passed == hit.passed,context)
                precondition(v.haul == hit.haul && game.book == saved && game.screen == .logbook,context)
                if elapsed == 30 {
                    precondition(v.animatingCrash && abs(v.crashTime-0.5) < 1e-7,context)
                }
            }
            precondition(!game.ride.animatingCrash && game.ride.crashTime == Voyage.crashDuration,context)
            precondition((0.9...1.2).contains(game.ride.crashTime) && Journal.load(defaults) == saved,context)
            game.key(.enter,down:true)
            game.key(.enter,down:false)
            precondition(game.screen == .harbor && game.ride.level == level && game.ride.crash == nil,context)
            precondition(game.ride.crashTime == 0 && !game.ride.animatingCrash && game.ride.distance == 0,context)
        }
    }
}
