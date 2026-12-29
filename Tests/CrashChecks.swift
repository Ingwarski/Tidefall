import Foundation

extension Checks {
    @MainActor static func crashes(_ defaults: UserDefaults) {
        let dt = 1.0 / 120
        var reefs = 0, animals = 0
        for level in Level.allCases {
            for rank in [0,4] {
                var gear = Journal()
                gear.rig = Array(repeating:rank,count:Gear.allCases.count)
                func approach(_ z: Double, _ x: Double) -> Voyage {
                    var ride = Voyage(level:level)
                    ride.launch(1,gear:gear)
                    ride.vertical = 0
                    ride.distance = z - 0.05
                    ride.passed = ride.marks.prefix { $0.z < ride.distance }.count
                    ride.x = x
                    ride.steer(x)
                    return ride
                }
                func checkHit(_ incoming: Voyage, _ cause: Crash, _ z: Double) {
                    var ride = incoming
                    let signals = ride.step(dt,gear:gear)
                    precondition(signals == [.rock] && ride.finished && !ride.arrived && ride.crash == cause)
                    precondition(ride.distance == z && ride.speed == 0 && ride.forwardSpeed == 0)
                    precondition(!ride.jump() && !ride.onShortcut && !ride.ridingWake)
                    let bank = ride.haul, passed = ride.passed
                    precondition(ride.step(dt,gear:gear).isEmpty)
                    precondition(ride.distance == z && ride.haul == bank && ride.passed == passed)
                }
                for reef in Voyage(level:level).marks where reef.kind == .reef {
                    let x = min(Voyage.width,max(-Voyage.width,reef.x))
                    let hit = approach(reef.z,x)
                    checkHit(hit,.reef,reef.z)
                    var clear = hit
                    clear.altitude = 1.2
                    _ = clear.step(dt,gear:gear)
                    precondition(!clear.finished && clear.crash == nil && clear.clearance > 0)
                    reefs += 1
                }
                for wave in level.wakes {
                    let x = wave.tail + wave.direction * 2
                    precondition(abs(x) < Voyage.width)
                    let hit = approach(wave.crossing,x)
                    precondition(hit.animalWarning?.crossing == wave.crossing)
                    checkHit(hit,.animal,wave.crossing)
                    for side in [-1.0,1.0] {
                        let edge = wave.x(at:wave.crossing) + side*(hit.wakeWidth-0.05)
                        var safe = approach(wave.crossing,min(Voyage.width,max(-Voyage.width,edge)))
                        precondition(safe.animalWarning == nil && safe.ridingWake)
                        _ = safe.step(dt,gear:gear)
                        precondition(!safe.finished && safe.crash == nil && safe.wakeMetres > 0)
                    }
                    var airborne = approach(wave.crossing,wave.tail + 0.6*wave.direction)
                    airborne.altitude = rank == 0 ? 1.55 : 2.4
                    _ = airborne.step(dt,gear:gear)
                    // The low elasmosaur tail can be cleared. A mosasaur's tall fin still blocks it.
                    precondition(airborne.finished == (wave.species == 1))
                    animals += 1
                }
            }
        }
        precondition(animals == 60 && reefs > 0)
        print("PASS",reefs,"reef contacts and clean jumps,",animals,"animal hits, safe wake edges and tail heights")

        // Where the reef and animal warnings overlap, the combined
        // jump-and-steer prompt must really offer a way through on starter gear.
        var dodge = Voyage()
        dodge.launch(1,gear:Journal())
        dodge.distance = 338
        dodge.speed = 36
        dodge.vertical = 0
        dodge.passed = dodge.marks.prefix { $0.z <= 338 }.count
        precondition(dodge.animalWarning?.direction == 1 && dodge.jumpWindow)
        precondition(dodge.jump())
        dodge.steer(-5)
        while dodge.distance < 356 && !dodge.finished { _ = dodge.step(dt,gear:Journal()) }
        precondition(!dodge.finished && dodge.crash == nil && dodge.x < -4)

        // Two actual rides from a full launch. No preset position or finish.
        let game = Session(store:defaults,audible:false)
        game.book = Journal()
        game.select(.coast)
        var time = 10.0
        func advance(_ count: Int) {
            for _ in 0..<count {
                time += 1.0/60
                game.advance(to:time)
            }
        }
        advance(1)
        for cause in [Crash.reef,.animal] {
            let before = game.book.bank
            game.key(.space,down:true)
            advance(66)
            game.key(.space,down:false)
            precondition(game.screen == .riding && game.ride.crash == nil)
            while game.screen == .riding && time < 60 {
                let v = game.ride
                if cause == .animal {
                    let pad = v.marks[v.passed...].first { $0.kind == .current }
                    let x = v.distance >= 290 ? 3.5 : (pad?.x ?? v.x)
                    game.steer(x)
                }
                advance(1)
            }
            let result = game.ride
            precondition(game.screen == .logbook && result.crash == cause && !game.canAdvance)
            precondition(result.distance == (cause == .reef ? 106 : 355))
            precondition(result.haul > 0 && game.book.bank == before + result.haul && game.book.passages == 0)
            let saved = game.book
            precondition(saved.best(for:.coast) == Int(result.distance) && Journal.load(defaults) == saved)
            game.bankRun()
            game.leap()
            advance(12)
            precondition(game.book == saved && game.ride.distance == result.distance)
            game.key(.enter,down:true)
            game.key(.enter,down:false)
            precondition(game.screen == .harbor && game.ride.crash == nil && game.ride.level == .coast)
        }
        print("PASS both live collision paths bank once, save best distance and replay the same crossing")
    }
}
