import Foundation

extension Checks {
    static func expectedTrails(_ level: Level) -> Int {
        // Odd turns always have a trail. A barrier on an even turn adds one.
        12 + level.world.barriers.filter { $0.isMultiple(of:2) }.count
    }
    @MainActor static func air(_ defaults: UserDefaults) {
        precondition(Voyage.coinValue == 2)
        for level in Level.allCases {
            let route = Voyage(level:level).marks
            let coins = route.filter { $0.kind == .coin }
            precondition(route.filter { $0.kind == .shelf }.count == (level == .coast ? 0 : level.rawValue + 1))
            if level.rawValue > 2 {
                let previous = Level(rawValue:level.rawValue-1)!
                precondition(level.waterDrag > previous.waterDrag && level.currentRadius < previous.currentRadius)
            }
            precondition(coins.count == 5 * expectedTrails(level))
            precondition(Set(coins.map { Int($0.z / 500) }) == [0,1,2])
            let first = coins.prefix(5)
            precondition(first.map(\.z) == [64,68,72,76,80] && first.allSatisfy { $0.x == 0 })
            for i in stride(from:0,to:coins.count,by:5) {
                let trail = coins[i..<(i+5)]
                precondition(zip(trail,trail.dropFirst()).allSatisfy { a,b in b.z - a.z == 4 })
                let h = trail.map(\.coinHeight)
                precondition(h[0] > 0 && h[0] < h[1] && h[1] < h[2] && h[3] == h[1] && h[4] == h[0])
            }
            for shelf in route where shelf.kind == .shelf {
                precondition(stride(from:2,to:coins.count,by:5).contains { coins[$0].z == shelf.z })
            }
            for rank in [0,4] {
                collectAll(level,rank:rank,defaults:defaults)
            }
            // Compare a grounded pass, an on-time jump and a late jump.
            for takeoff in [Double.infinity,56,70] {
                let game = Session(store:defaults,audible:false)
                game.book = Journal()
                game.select(level)
                let initial = game.book.bank
                game.advance(to:100)
                game.accessibleLaunch()
                var jumped = false
                for frame in 1...300 {
                    if !jumped && game.ride.distance >= takeoff {
                        game.key(.space,down:true)
                        game.key(.space,down:false)
                        jumped = true
                    }
                    let prior = game.ride.airCoins
                    game.advance(to:100 + Double(frame)/60)
                    let count = game.ride.airCoins
                    precondition((0...1).contains(count-prior))
                    let reached = first.prefix { $0.z <= game.ride.distance }.count
                    precondition(count <= reached && (takeoff != 56 || count == reached))
                    if game.ride.distance >= 81 { break }
                }
                precondition(game.ride.distance >= 81)
                if !jumped { precondition(game.ride.airCoins == 0) }
                if takeoff == 70 { precondition((1...4).contains(game.ride.airCoins)) }
                let haul = game.ride.haul
                game.pause()
                game.bankRun()
                game.bankRun()
                precondition(Journal.load(defaults).bank == initial + haul)
            }
        }

        // At lower speeds the takeoff window can open inside the trail.
        var slow = Voyage()
        slow.speed = 12
        let cues: [(Double, Voyage.CoinCue?)] = [(63.5, .approach(1)), (64.5, nil), (66.5, .jump)]
        for (distance, cue) in cues {
            slow.distance = distance
            slow.passed = slow.marks.prefix { $0.z <= distance }.count
            precondition(slow.coinCue(gear:Journal()) == cue)
        }

        let dt = 1.0/120
        var upgraded = Journal()
        for item in [Gear.springs, .magnet, .guardRails] { upgraded.rig[item.rawValue] = 4 }
        func approach(_ z: Double, x: Double, gear: Journal, level: Level = .coast) -> Voyage {
            var ride = Voyage(level:level)
            ride.launch(1,gear:gear,variant:0)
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
        let apex = Voyage().marks.first { $0.kind == .coin && $0.z == 72 }!.coinHeight
        precondition(collect(apex-0.05) == 0 && collect(apex+0.05) == 1)
        precondition(collect(apex+0.05,x:3) == 0 && collect(apex+0.05,x:3,gear:upgraded) == 1)
        precondition(collect(apex+0.05,x:4,gear:upgraded) == 0 && collect(0,gear:upgraded) == 0)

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
        let reef = Voyage().marks.first { $0.kind == .reef }!
        for gear in [Journal(),upgraded] {
            var ride = approach(reef.z,x:reef.x,gear:gear)
            _ = ride.step(dt,gear:gear)
            precondition(ride.reefs == 1 && ride.finished && ride.crash == .reef && ride.speed == 0)
        }
        // Guard rails extend the countdown at both slow and capped speeds.
        // They must never turn an early warning into a premature takeoff cue.
        let shelf = Voyage(level:.ice).marks.first { $0.kind == .shelf }!
        for rank in 0...4 {
            var board = Journal()
            board.rig[Gear.guardRails.rawValue] = rank
            for speed in [20.0, 35.0] {
                let limit = (speed == 20 ? 42 : 60) + 5*rank
                var ride = approach(shelf.z,x:0,gear:board,level:.ice)
                ride.speed = speed
                for ahead in [limit+1,limit,24,9] {
                    ride.distance = shelf.z-Double(ahead)
                    ride.passed = ride.marks.prefix { $0.z <= ride.distance }.count
                    precondition(ride.shelfWarning == ((24...limit).contains(ahead) ? ahead : nil))
                    precondition(ride.shelfAhead == (ahead == 9))
                }
            }
        }
        print("PASS sequential coin trails, late and missed jumps, single credit, magnet, springs and guard rails")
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
            let target = v.marks[v.passed...].first { $0.kind == .current || $0.kind == .coin }
            let delta = (target?.x ?? v.x) - v.x
            let direction: SurfKey? = abs(delta) <= 0.9 ? nil : (delta < 0 ? .left : .right)
            if active != direction {
                if let active { game.key(active,down:false) }
                if let direction { game.key(direction,down:true) }
                active = direction
            }
            if v.guidedCoinCue(gear:game.book)?.takeoff == true || v.shelfAhead {
                game.key(.space,down:true)
                game.key(.space,down:false)
                jumps += 1
            }
            let before = v.airCoins
            advance(6)
            let after = game.ride
            if after.airCoins != before {
                precondition(after.airCoins == before+1)
                precondition(after.lastCoins == (before % 5)+1, "\(level) \(rank) at \(after.distance), count \(after.airCoins)")
                precondition(after.coinFlash > 0)
                if after.trailOverShelf {
                    precondition(level.barrierCount > 0 && after.lastCoins >= 3)
                }
            }
        }
        let ride = game.ride
        precondition(game.screen == .logbook && ride.arrived && ride.longest == 25 && ride.reefs == 0, "\(level) \(rank) at \(ride.distance), chain \(ride.longest), impacts \(ride.reefs)")
        precondition(ride.shelvesCleared == level.barrierCount && ride.crash == nil)
        precondition(jumps == expectedTrails(level) && ride.airCoins == 5*jumps)
        precondition(game.book.bank == bank + ride.haul && ride.coinAmber == (10+rank)*jumps)
        print("PASS", level.title, "gear rank", rank, "collected", ride.airCoins, "coins on cue, chain", ride.longest)
    }
}
