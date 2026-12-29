import Foundation

extension Checks {
    @MainActor static func icefallChecks(_ defaults: UserDefaults) {
        let dt = 1.0/120
        for level in Level.allCases {
            let blocks = Voyage(level:level).icefalls
            let polar = level == .ice || level == .frost
            precondition(blocks.map(\.z) == (polar ? [1188,1248] : []),level.title)
            for block in blocks {
                let context = "\(level.title) at \(block.z) m"
                let gear = Journal()
                func approach(_ ahead: Double, _ x: Double, _ rig: Journal = Journal()) -> Voyage {
                    var ride = Voyage(level:level)
                    ride.launch(1,gear:rig)
                    ride.vertical = 0
                    ride.speed = 38
                    ride.distance = block.z - ahead
                    ride.passed = ride.marks.prefix { $0.z <= ride.distance }.count
                    ride.x = x
                    ride.steer(x)
                    return ride
                }

                // Only the board position at the crossing counts. Include
                // carves that switch sides of the boundary within one tick.
                for side in [-1.0,1.0] {
                    for hit in [true,false] {
                        let direction = hit ? side : -side
                        let x = block.x + side*block.radius - direction*0.04
                        for rate in [0.0,12.0] {
                            var ride = approach(0.05,x)
                            ride.lateral = direction*rate
                            if rate != 0 { ride.steer(x + direction*2) }
                            let signals = ride.step(dt,gear:gear)
                            precondition(ride.finished == hit && ride.iceWarning == nil,context)
                            if hit {
                                precondition(ride.crash == .icefall && ride.distance == block.z,context)
                                precondition(block.hits(ride.x),context)
                                precondition(signals == [.rock] && ride.forwardSpeed == 0,context)
                            } else {
                                precondition(ride.crash == nil && ride.distance > block.z,context)
                            }
                        }
                    }
                }

                // Launch after the preceding reef or shelf. Even fully
                // upgraded springs cannot clear the face of the block.
                var high = gear
                high.rig[Gear.springs.rawValue] = 4
                var air = approach(19,block.x,high)
                precondition(air.jump())
                for _ in 0..<90 where !air.finished { _ = air.step(dt,gear:high) }
                precondition(air.crash == .icefall && air.distance == block.z && air.altitude > 2.3,context)

                // React 300 ms after the warning, clearing the intervening
                // reef or shelf and steering to the current just past the ice.
                var dodge = approach(56.05,block.x)
                let current = dodge.marks.first { $0.kind == .current && $0.z > block.z }!
                precondition(current.x == block.channel && current.z == block.z+2,context)
                precondition(dodge.iceWarning == nil,context)
                var cracks = 0, splashes = 0
                for tick in 0..<240 {
                    if tick == 37 { // Tick 0 crossed the warning plane, then 36 fixed steps elapsed.
                        precondition(dodge.jump(),context)
                        dodge.steer(current.x)
                    }
                    let prior = dodge.distance
                    let signals = dodge.step(dt,gear:gear)
                    precondition(!dodge.finished && dodge.crash == nil,context)
                    let visible = dodge.distance >= block.z-56 && dodge.distance < block.z
                    precondition((dodge.iceWarning?.z == block.z) == visible,context)
                    for signal in signals where signal == .fracture || signal == .plunge {
                        let plane = block.z - (signal == .fracture ? 56 : 6)
                        precondition(prior < plane && dodge.distance >= plane,context)
                        if signal == .fracture { cracks += 1 } else { splashes += 1 }
                    }
                    if dodge.distance >= current.z { break }
                }
                precondition(cracks == 1 && splashes == 1 && dodge.chain == 1,context)

                // Use the real launch ticket and session clock to check
                // immediate banking separately from the visual aftermath.
                let game = Session(store:defaults,audible:false)
                game.select(level)
                let before = game.book.bank
                game.advance(to:10)
                game.accessibleLaunch()
                game.ride = approach(0.05,block.x,game.book)
                game.advance(to:10 + 1.0/60)
                let hit = game.ride, saved = game.book
                precondition(game.screen == .logbook && hit.crash == .icefall && !game.canAdvance,context)
                precondition(hit.distance == block.z && hit.impactSpeed > 37 && hit.speed == 0,context)
                precondition(hit.animatingCrash && hit.crashTime == 0 && hit.iceWarning == nil,context)
                precondition(hit.haul > 0 && saved.bank == before + hit.haul && Journal.load(defaults) == saved,context)
                game.bankRun()
                for frame in 2...91 {
                    game.advance(to:10 + Double(frame)/60)
                    let v = game.ride
                    precondition(v.time == hit.time && v.distance == hit.distance && v.passed == hit.passed,context)
                    precondition(v.haul == hit.haul && game.book == saved && game.screen == .logbook,context)
                    if frame == 31 {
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
        print("PASS four icefalls, warning and splash cues, edge carves, jump hits, 300 ms dodges, single bank and crash replay")
    }
}
