import Foundation

extension Checks {
    // Play through the approach, allowing 300 ms to react to each jump.
    // A test starting just before the wall misses a conflicting earlier cue.
    static func aqueductWall() {
        for rank in [0,4] {
            var gear = Journal()
            gear.rig = Array(repeating:rank,count:Gear.allCases.count)
            for speed in [24.0,32,38] {
                for x in [-3.5,-2.35,0] {
                    var v = Voyage(level:.ruins)
                    v.launch(1,gear:gear,variant:0)
                    v.speed = speed
                    v.vertical = 0
                    v.distance = 711
                    v.passed = v.marks.prefix { $0.z <= v.distance }.count
                    v.x = x
                    v.steer(x)
                    var reaction = 0, jumps = 0
                    var warned = false
                    while !v.finished && v.distance < 875 {
                        if v.distance > 740 && v.shelfWarning != nil { warned = true }
                        if v.jumpWindow && reaction == 0 { reaction = 36 }
                        _ = v.step(1.0/120,gear:gear)
                        if reaction > 0 {
                            reaction -= 1
                            if reaction == 0 {
                                if v.distance > 800 { precondition(warned && v.shelfAhead) }
                                precondition(v.jumpWindow && v.jump())
                                jumps += 1
                            }
                        }
                    }
                    precondition(!v.finished && v.crash == nil && v.shelvesCleared == 2 && v.lastShelf == 860)
                    precondition(jumps == (x == 0 ? 3 : 2))
                }
            }
        }
        print("PASS 18 continuous approaches to the 860 m wall with 300 ms reaction time")
    }

    @MainActor static func ice(_ defaults: UserDefaults) {
        aqueductWall()
        // Every full-width hazard must stop the ride at its crossing plane,
        // even with all gear equipped and the board at the edge of the course.
        var barriers = 0
        for level in Level.allCases {
            for shelf in Voyage(level:level).marks where shelf.kind == .shelf {
                barriers += 1
                for rank in [0,4] {
                    var board = Journal()
                    board.rig = Array(repeating:rank,count:Gear.allCases.count)
                    for x in [-Voyage.width,0,Voyage.width] {
                        var ride = Voyage(level:level)
                        ride.launch(1,gear:board,variant:0)
                        ride.vertical = 0
                        ride.speed = 30
                        ride.x = x
                        ride.steer(x)
                        ride.distance = shelf.z - 42
                        ride.passed = ride.marks.prefix { $0.z <= ride.distance }.count
                        precondition(ride.shelfWarning == 42 && !ride.shelfAhead)
                        ride.distance = shelf.z - 13
                        ride.passed = ride.marks.prefix { $0.z <= ride.distance }.count
                        precondition(ride.shelfWarning == nil && ride.shelfAhead)
                        var jumped = ride
                        precondition(jumped.jump() && !jumped.jumpWindow && jumped.shelfWarning == nil)
                        var hits = 0
                        for _ in 0..<60 {
                            if ride.step(1.0/120,gear:board).contains(.rock) { hits += 1 }
                            _ = jumped.step(1.0/120,gear:board)
                        }
                        precondition(hits == 1 && ride.impact > 0 && ride.crash == .barrier)
                        precondition(ride.finished && !ride.arrived && ride.distance == shelf.z && ride.speed == 0)
                        precondition(ride.shelvesCleared == 0 && !ride.jump() && ride.step(1.0/120,gear:board).isEmpty)
                        // Some barriers cut through a wake. The grounded rider
                        // keeps any wake earnings up to the moment of impact.
                        precondition(ride.earned == ride.wakeAmber)
                        precondition(!jumped.finished && jumped.crash == nil && jumped.distance > shelf.z)
                        precondition(jumped.impact == 0 && jumped.clearedShelf && jumped.shelvesCleared == 1)
                        precondition(jumped.earned == Voyage.shelfBonus + rank + jumped.coinAmber)
                    }
                }
            }
        }
        precondition(barriers == 63)
        print("PASS",barriers,"barriers, fatal hits and rewarded jumps at both edges and center, starter and max gear")
        let game = Session(store: defaults, audible: false)
        var now = 100.0
        func advance(_ count: Int) {
            for _ in 0..<count {
                now += 1.0 / 60
                game.advance(to: now)
            }
        }
        func press(_ key: SurfKey) {
            game.key(key, down: true)
            game.key(key, down: false)
        }
        func launch(_ level: Level) {
            precondition(game.screen == .harbor && game.ride.level == level)
            game.key(.space, down: true)
            press(level == .coast ? .two : .one)
            advance(66)
            precondition(game.tension == 1)
            game.key(.space, down: false)
            precondition(game.screen == .riding && game.ride.level == level)
        }
        func cross(_ level: Level) {
            let bank = game.book.bank
            launch(level)
            var direction: SurfKey?
            var jumps = 0
            for _ in 0..<1600 {
                guard game.screen == .riding else { break }
                let ride = game.ride
                let lane = ride.marks[ride.passed...].first { $0.kind == .current }?.x ?? ride.x
                let offset = lane - ride.x
                let key: SurfKey? = abs(offset) < 0.9 ? nil : (offset < 0 ? .left : .right)
                if key != direction {
                    if let direction { game.key(direction, down: false) }
                    if let key { game.key(key, down: true) }
                    direction = key
                }
                if ride.jumpWindow && ride.shelfAhead {
                    press(.space)
                    jumps += 1
                }
                advance(6)
            }
            if let direction { game.key(direction, down: false) }
            precondition(game.screen == .logbook && game.ride.arrived && game.ride.level == level)
            precondition(game.ride.reefs == 0 && jumps == (level == .ice ? 3 : 0))
            precondition(game.ride.shelvesCleared == jumps && game.best(for: level) == Int(Voyage.goal))
            precondition(game.book.bank == bank + game.ride.haul)
            press(.enter)
            let next: Level = level == .coast ? .ice : .mangrove
            precondition(game.screen == .harbor && game.ride.level == next && game.ride.distance == 0)
        }

        advance(1)
        press(.two)
        precondition(game.ride.level == .ice && game.ride.marks.filter { $0.kind == .shelf }.count == 3)
        press(.one)
        precondition(game.ride.level == .coast && !game.ride.marks.contains { $0.kind == .shelf })
        cross(.coast)
        precondition(game.best(for: .ice) == 0)
        launch(.ice)
        advance(90)
        press(.one)
        game.select(.coast)
        precondition(game.screen == .riding && game.ride.level == .ice)
        press(.escape)
        game.bankRun()
        let partial = Int(game.ride.distance)
        precondition(partial > 0 && game.best(for: .ice) == partial)
        precondition(game.best(for: .coast) == Int(Voyage.goal))
        game.harbor()
        cross(.ice)

        let balance = game.book.bank
        game.show(.outfitter)
        game.buy(.sling)
        game.back()
        game.select(.coast)
        precondition(game.ride.level == .coast && game.book.rig[0] == 1 && game.book.bank == balance - 12)
        game.select(.ice)
        let restored = Session(store: defaults, audible: false)
        precondition(restored.ride.level == .ice && restored.book == game.book)
        precondition(restored.best(for: .ice) == Int(Voyage.goal) && restored.best(for: .coast) == Int(Voyage.goal))
        print("PASS keyboard crossings, three ice jumps, level selection, replay, records and shared gear")
    }
}
