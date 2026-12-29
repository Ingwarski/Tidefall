import Foundation

extension Checks {
    @MainActor static func air(_ defaults: UserDefaults) {
        precondition(Voyage.coinValue == 2)
        for level in Level.allCases {
            let route = Voyage(level:level).marks
            let stacks = route.filter { $0.kind == .coins }
            precondition(stacks.first?.z == 72 && stacks.first?.x == 0)
            precondition(Set(stacks.map { Int($0.z / 500) }) == [0,1,2])
            for shelf in route where shelf.kind == .shelf {
                precondition(stacks.contains { $0.z == shelf.z })
            }
            for rank in [0,4] {
                collectAll(level,rank:rank,defaults:defaults)
            }
            // Play the same line twice. Only the deliberate jump should earn coins.
            for jumping in [false,true] {
                let game = Session(store:defaults,audible:false)
                game.book = Journal()
                game.select(level)
                let initial = game.book.bank
                game.advance(to:100)
                game.accessibleLaunch()
                var jumped = false
                for frame in 1...300 {
                    if jumping && !jumped && 72 - game.ride.distance <= game.ride.speed * 0.5 {
                        game.key(.space,down:true)
                        game.key(.space,down:false)
                        jumped = true
                    }
                    game.advance(to:100 + Double(frame)/60)
                    if game.ride.distance >= 73 { break }
                }
                precondition(game.ride.distance >= 73 && game.ride.airCoins == (jumping ? 3 : 0))
                let haul = game.ride.haul
                game.pause()
                game.bankRun()
                game.bankRun()
                precondition(Journal.load(defaults).bank == initial + haul)
            }
        }

        let dt = 1.0/120
        var upgraded = Journal()
        for item in [Gear.springs, .magnet, .guardRails] { upgraded.rig[item.rawValue] = 4 }
        func approach(_ z: Double, x: Double, gear: Journal) -> Voyage {
            var ride = Voyage()
            ride.launch(1,gear:gear)
            ride.distance = z - 0.05
            ride.passed = ride.marks.prefix { $0.z < ride.distance }.count
            ride.vertical = 0
            ride.x = x
            ride.target = x
            return ride
        }
        func collect(_ height: Double, x: Double = 0, gear: Journal = Journal()) -> Int {
            var ride = approach(72,x:x,gear:gear)
            ride.altitude = height
            _ = ride.step(dt,gear:gear)
            let coins = ride.airCoins
            _ = ride.step(dt,gear:gear)
            precondition(ride.airCoins == coins && ride.earned == coins * Voyage.coinValue)
            return coins
        }
        precondition([0.45,0.7,1.2,1.6].map { collect($0) } == [0,1,2,3])
        precondition(collect(1.6,x:3) == 0 && collect(1.6,x:3,gear:upgraded) == 3)
        precondition(collect(1.6,x:4,gear:upgraded) == 0 && collect(0,gear:upgraded) == 0)

        func flight(_ gear: Journal) -> (peak: Double, ticks: Int) {
            var ride = approach(72,x:0,gear:gear)
            precondition(ride.jump())
            var peak = 0.0
            for tick in 1...180 {
                _ = ride.step(dt,gear:gear)
                peak = max(peak,ride.altitude)
                if ride.altitude == 0 { return (peak,tick) }
            }
            preconditionFailure("Jump did not land")
        }
        let base = flight(Journal()), high = flight(upgraded)
        precondition(abs(high.peak/base.peak - 1.4) < 0.01 && abs(high.ticks-base.ticks) <= 1)
        let reef = Voyage.course.first { $0.kind == .reef }!
        func impactSpeed(_ gear: Journal) -> Double {
            var ride = approach(reef.z,x:reef.x,gear:gear)
            _ = ride.step(dt,gear:gear)
            precondition(ride.reefs == 1)
            return ride.speed
        }
        let delta = 29 - (0.66 + 29*29*0.00135)*dt
        let fullLoss = delta - impactSpeed(Journal())
        precondition(abs((delta - impactSpeed(upgraded)) / fullLoss - 0.40) < 0.0001)
        print("PASS both levels' jump rewards, single credit, height tiers, magnet, springs and guard rails")
    }

    // Follow the route with a keyboard sampled every 100 ms. Jump only on
    // the same takeoff cues shown to the player, without preset timestamps.
    @MainActor static func collectAll(_ level: Level, rank: Int, defaults: UserDefaults) {
        let game = Session(store:defaults,audible:false)
        game.select(level)
        game.book.rig = Array(repeating:rank,count:Gear.allCases.count)
        let bank = game.book.bank
        var time = 20.0
        func advance(_ count: Int) {
            for _ in 0..<count {
                time += 1.0/60
                game.advance(to:time)
            }
        }
        advance(1)
        game.key(.space,down:true)
        advance(66)
        game.key(.space,down:false)
        var active: SurfKey?
        var jumps = 0
        while game.screen == .riding && time < 150 {
            let v = game.ride
            let target = v.marks[v.passed...].first { $0.kind == .current || $0.kind == .coins }
            let delta = (target?.x ?? v.x) - v.x
            let direction: SurfKey? = abs(delta) <= 0.9 ? nil : (delta < 0 ? .left : .right)
            if active != direction {
                if let active { game.key(active,down:false) }
                if let direction { game.key(direction,down:true) }
                active = direction
            }
            if v.coinCue(gear:game.book)?.takeoff == true || v.shelfAhead {
                game.key(.space,down:true)
                game.key(.space,down:false)
                jumps += 1
            }
            advance(6)
        }
        let ride = game.ride
        precondition(game.screen == .logbook && ride.arrived && ride.longest == 25 && ride.reefs == 0)
        precondition(jumps == (level == .ice ? 15 : 12) && ride.airCoins == 3*jumps)
        precondition(game.book.bank == bank + ride.haul && ride.coinAmber == 6*jumps)
        print("PASS", level.title, "gear rank", rank, "collected", ride.airCoins, "coins on cue, chain", ride.longest)
    }
}
