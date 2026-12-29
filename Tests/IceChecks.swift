import Foundation

extension Checks {
    @MainActor static func ice(_ defaults: UserDefaults) {
        for shelf in Voyage(level:.ice).marks where shelf.kind == .shelf {
            for x in [-Voyage.width, 0, Voyage.width] {
                var ride = Voyage(level:.ice)
                ride.distance = shelf.z - 42
                ride.speed = 30
                ride.x = x
                ride.target = x
                ride.passed = ride.marks.prefix { $0.z <= ride.distance }.count
                precondition(ride.shelfWarning == 42 && !ride.shelfAhead)
                ride.distance = shelf.z - 13
                ride.passed = ride.marks.prefix { $0.z <= ride.distance }.count
                precondition(ride.shelfWarning == nil && ride.shelfAhead)
                var jumped = ride
                precondition(jumped.jump() && !jumped.jumpWindow && jumped.shelfWarning == nil)
                for _ in 0..<60 {
                    _ = ride.step(1.0/120,gear:Journal())
                    _ = jumped.step(1.0/120,gear:Journal())
                }
                precondition(ride.impact > 0 && ride.speed < jumped.speed && ride.shelvesCleared == 0)
                precondition(jumped.impact == 0 && jumped.clearedShelf && jumped.shelvesCleared == 1)
                precondition(jumped.earned == ride.earned + Voyage.shelfBonus + jumped.coinAmber)
            }
        }
        print("PASS shelf warnings, jump timing, hit penalty and bonus across the full channel")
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
