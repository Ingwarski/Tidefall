import Foundation

extension Checks {
    @MainActor static func passageChecks(_ defaults: UserDefaults) {
        for level in Level.allCases {
            for rank in [0,4] {
                passageRide(level,rank:rank,defaults:defaults)
            }
        }
        print("PASS keyboard cave entry, crystal, three tricks and finish ghosts on every course with starter and max gear")
    }

    @MainActor private static func passageRide(_ level: Level, rank: Int, defaults: UserDefaults) {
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

        // Two coin arcs and the reef slot just before the cave. Jump even
        // on courses where the approach happens to miss that side reef.
        let moves: [(Double,SurfKey,Trick)] = [(72,.j,.spin),(197,.k,.flip)]
        var caveTakeoff: Int?
        var move = 0
        var held: SurfKey?
        var sawEntrance = false
        while game.screen == .riding && frame < 60*90 {
            let ride = game.ride
            let context = "\(level.title), rank \(rank), \(ride.distance) m, x \(ride.x)"
            if ride.caveVisible { sawEntrance = true }
            precondition(ride.enteredCave == (ride.distance >= 690),context)
            precondition(ride.underground == (690..<774).contains(ride.distance),context)
            precondition(ride.treasure == (ride.distance >= 758),context)

            let remaining = ride.marks[ride.passed...]
            let next = remaining.first { $0.kind == .current }
            var target = ride.activeWake?.x(at:ride.distance+5) ?? next?.x ?? ride.x
            if ride.caveVisible && ride.distance >= 650 { target = ride.passage.mouth }
            if ride.underground { target = ride.passage.center(at:ride.distance+5) }
            let dx = target - ride.x
            let key: SurfKey? = abs(dx) < 0.4 ? nil : (dx < 0 ? .left : .right)
            if key != held {
                if let held { game.key(held,down:false) }
                if let key { game.key(key,down:true) }
                held = key
            }

            let lead = 0.48 * ride.forwardSpeed
            if ride.caveJump && caveTakeoff == nil { caveTakeoff = frame + 18 }
            if frame == caveTakeoff {
                precondition(ride.caveJump && move == 2,context)
                tap(.space)
                tap(.l)
                precondition(game.ride.trick == .grab,context)
                move += 1
            } else if move < moves.count && moves[move].0 - ride.distance <= lead {
                tap(.space)
                tap(moves[move].1)
                precondition(game.ride.trick == moves[move].2,context)
                move += 1
            } else if ride.shelfAhead, let shelf = remaining.first(where:{ $0.kind == .shelf }),
                      shelf.z - ride.distance <= lead {
                tap(.space)
                precondition(game.ride.jumping,context)
            }
            tick()
        }

        let ride = game.ride
        let context = "\(level.title), rank \(rank), \(ride.distance) m, crash \(String(describing:ride.crash))"
        precondition(game.screen == .logbook && ride.arrived && ride.crash == nil,context)
        precondition(sawEntrance && ride.treasure && ride.trickCount == 3,context)
        precondition(ride.shelvesCleared == level.barrierCount && ride.peril.escapes == 2,context)
        precondition(Mission.allCases.allSatisfy { game.book.completed($0,on:level) },context)
        guard let ghost = GhostTrace.load(level,night:false,from:defaults) else { preconditionFailure(context) }
        precondition(abs(ghost.time - min(previous,ride.time)) < 1e-7,context)
        precondition(ghost.sample(at:ghost.time)?.distance == Voyage.goal,context)
        print("PASS",level.title,"rank",rank,"crystal, tricks",ride.trickCount,"ghost",ghost.time)
    }
}
