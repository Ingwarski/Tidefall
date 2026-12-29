import Foundation

extension Checks {
    @MainActor static func passageChecks(_ defaults: UserDefaults) {
        // Check a clean journal before any other ride earns a crystal stamp.
        passageRide(.coast,rank:0,defaults:defaults,visits:[])
        for level in Level.allCases {
            for rank in [0,4] {
                passageRide(level,rank:rank,defaults:defaults)
            }
        }
        // Miss the first gate, enter the second and miss the third. Even
        // crossing both skipped crystals in their lane must not award them.
        passageRide(.coast,rank:0,defaults:defaults,visits:[1])
        print("PASS three caves per course with starter and max gear, 300 ms cave jumps, skipped gates, tricks and ghosts")
    }

    @MainActor private static func passageRide(_ level: Level, rank: Int, defaults: UserDefaults,
                                                visits: Set<Int> = [0,1,2]) {
        let game = Session(store:defaults,audible:false)
        game.book.rig = Array(repeating:rank,count:Gear.allCases.count)
        var frame = 0
        func tick() {
            frame += 1
            game.advance(to:10 + Double(frame)/60)
        }
        func tap(_ key: SurfKey) {
            precondition(game.key(key,down:true) && game.key(key,down:false))
        }
        tap(SurfKey.levelKeys[level.rawValue-1])
        precondition(game.ride.level == level && game.ride.board == .classic && !game.ride.night)
        let previous = game.rival?.time ?? .infinity
        tick()
        game.key(.space,down:true)
        for _ in 0..<66 { tick() }
        precondition(game.tension == 1)
        game.key(.space,down:false)

        let entries = [210.0,690.0,1410.0]
        let moves: [(SurfKey,Trick)] = [(.j,.spin),(.k,.flip),(.l,.grab)]
        var caveTakeoff: Int?
        var turnAt = 0
        var approach: Passage?
        var openingJump = false
        var held: SurfKey?
        var seen = Set<Int>(), jumps = Set<Int>(), crossed = Set<Int>()
        while game.screen == .riding && frame < 60*90 {
            let ride = game.ride
            let context = "\(level.title), rank \(rank), \(ride.distance) m, x \(ride.x), visits \(visits.sorted())"
            let cave = ride.passage
            if ride.caveVisible {
                precondition(entries.indices.contains(cave.index) && cave.entry == entries[cave.index],context)
                precondition(cave.gem == cave.entry+68 && cave.exit == cave.entry+84,context)
                if seen.insert(cave.index).inserted { turnAt = frame+18 }
                approach = cave
            }
            let entered = visits.filter { ride.distance >= entries[$0] }
            let found = visits.filter { ride.distance >= entries[$0]+68 }
            precondition(ride.enteredCaves == entered && ride.crystals == found,context)
            precondition(ride.treasure == !found.isEmpty,context)
            precondition(ride.underground == entered.contains { ride.distance < entries[$0]+84 },context)
            if ride.distance >= cave.entry && ride.distance < cave.exit {
                precondition(ride.enteredCave == visits.contains(cave.index),context)
            }

            let remaining = ride.marks[ride.passed...]
            let next = remaining.first { $0.kind == .current }
            var target = ride.activeWake?.x(at:ride.distance+5) ?? next?.x ?? ride.x
            if ride.caveVisible && visits.contains(cave.index) && frame >= turnAt && ride.distance >= cave.entry-40 {
                target = cave.mouth
            }
            if ride.underground { target = cave.center(at:ride.distance+5) }
            let dx = target - ride.x
            let key: SurfKey? = abs(dx) < 0.4 ? nil : (dx < 0 ? .left : .right)
            if key != held {
                if let held { game.key(held,down:false) }
                if let key { game.key(key,down:true) }
                held = key
            }

            let lead = 0.48 * ride.forwardSpeed
            // React to the displayed cave cue with the same 18-frame delay
            // at every gate, including a gate on the far side of a reef.
            if ride.caveJump && caveTakeoff == nil { caveTakeoff = frame + 18 }
            if frame == caveTakeoff {
                precondition(ride.caveJump && !jumps.contains(cave.index),context)
                jumps.insert(cave.index)
                tap(.space)
                let (button,move) = moves[cave.index]
                tap(button)
                precondition(game.ride.trick == move,context)
                caveTakeoff = nil
            } else if !openingJump && 72 - ride.distance <= lead {
                tap(.space)
                precondition(game.ride.jumping,context)
                openingJump = true
            } else if ride.shelfAhead, let shelf = remaining.first(where:{ $0.kind == .shelf }),
                      shelf.z - ride.distance <= lead {
                tap(.space)
                precondition(game.ride.jumping,context)
            }
            tick()
            if let cave = approach, ride.distance < cave.gem && game.ride.distance >= cave.gem {
                precondition(abs(game.ride.x-cave.crystal) <= ride.caveRadius,context)
                crossed.insert(cave.index)
            }
        }

        let ride = game.ride
        let context = "\(level.title), rank \(rank), \(ride.distance) m, crash \(String(describing:ride.crash))"
        precondition(game.screen == .logbook && ride.arrived && ride.crash == nil,context)
        precondition(seen == [0,1,2] && jumps == seen && crossed == seen,context)
        precondition(ride.enteredCaves == visits && ride.crystals == visits && ride.trickCount == 3,context)
        precondition(ride.shelvesCleared == level.barrierCount && ride.peril.escapes == 2,context)
        precondition(game.book.completed(.finish,on:level) && game.book.completed(.aerial,on:level),context)
        precondition(game.book.completed(.treasure,on:level) == !visits.isEmpty,context)
        guard let ghost = GhostTrace.load(level,night:false,from:defaults) else { preconditionFailure(context) }
        precondition(abs(ghost.time - min(previous,ride.time)) < 1e-7,context)
        precondition(ghost.sample(at:ghost.time)?.distance == Voyage.goal,context)
        print("PASS",level.title,"rank",rank,"crystals",ride.crystals.sorted(),"tricks",ride.trickCount,"ghost",ghost.time)
    }
}
