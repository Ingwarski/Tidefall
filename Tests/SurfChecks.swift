import Foundation

extension Checks {
    @MainActor static func surf(_ defaults: UserDefaults) {
        let gear = Journal()
        let dt = 1.0 / 120
        for level in Level.allCases {
            // Start on the water without collecting marks earlier in the crossing.
            func approach(_ z: Double, _ x: Double) -> Voyage {
                var v = Voyage(level: level)
                v.speed = 29
                v.distance = z
                v.passed = v.marks.prefix { $0.z <= z }.count
                v.x = x
                v.steer(x)
                return v
            }
            func advance(_ v: inout Voyage, to z: Double) {
                while v.distance < z {
                    precondition(!v.finished && v.time < 10)
                    _ = v.step(dt, gear: gear)
                }
            }

            // Match the first turquoise current using the actual takeoff cue.
            var hit = approach(5, 0)
            while !hit.perfectCue && hit.distance < 50 && !hit.finished { _ = hit.step(dt, gear: gear) }
            precondition(hit.perfectCue)
            var wide = approach(hit.distance, 1.5)
            wide.speed = hit.speed
            var grounded = hit
            var late = approach(40, 0)
            // Land the launch arc itself on the pad. Only a player's jump qualifies.
            var launch = Voyage(level: level)
            launch.launch(1, gear: gear)
            launch.distance = 27
            launch.passed = launch.marks.prefix { $0.z <= 27 }.count
            advance(&launch, to: 55)
            precondition(launch.chain == 1 && launch.perfectLandings == 0)
            precondition(hit.jump() && wide.jump() && late.jump())
            advance(&hit, to: 55)
            precondition(hit.perfectLandings == 1 && hit.perfectFlash > 0 && hit.forwardSpeed > hit.speed)
            advance(&hit, to: 61)
            precondition(hit.perfectLandings == 1)
            advance(&grounded, to: 55)
            advance(&wide, to: 55)
            advance(&late, to: 75)
            precondition(grounded.perfectLandings == 0 && wide.perfectLandings == 0 && late.perfectLandings == 0)

            let course = Voyage(level: level)
            precondition(course.forks.count == 3 && Voyage.shortcutBonus == 12)
            for fork in course.forks {
                let start = fork.rockZ - 28
                var safe = approach(start, fork.safeX)
                var missed = approach(start, fork.goldX)
                // The ordinary hazard window opens slightly earlier. It must
                // not replace the route choice before the shortcut cue.
                precondition(!missed.shortcutJump && !missed.jumpWindow)
                advance(&missed, to: fork.rockZ - 20)
                precondition(!missed.shortcutJump && !missed.jumpWindow)
                advance(&safe, to: fork.exit + 1)
                advance(&missed, to: fork.rockZ)
                precondition(safe.reefs == 0 && safe.shortcuts == 0 && safe.chain == 1)
                precondition(missed.finished && missed.crash == .reef && missed.speed == 0)
                precondition(missed.reefs == 1 && !missed.onShortcut && missed.shortcutAmber == 0)
                precondition(missed.distance < fork.exit && missed.step(dt,gear:gear).isEmpty)

                var peeledOff = approach(start, fork.goldX)
                advance(&peeledOff, to:fork.rockZ-15)
                precondition(peeledOff.shortcutJump && peeledOff.jumpWindow && peeledOff.jump())
                advance(&peeledOff, to:fork.rockZ+1)
                precondition(peeledOff.onShortcut)
                peeledOff.steer(fork.safeX)
                advance(&peeledOff, to:fork.exit+1)
                precondition(peeledOff.shortcutAmber == 0 && !peeledOff.onShortcut)

                let game = Session(store: defaults, audible: false)
                game.select(level)
                let bank = game.book.bank
                game.advance(to: 100)
                game.accessibleLaunch()
                game.ride = approach(start, fork.goldX)
                var jumped = false
                for frame in 1...300 {
                    if !jumped && game.ride.shortcutJump {
                        game.key(.space, down: true)
                        game.key(.space, down: false)
                        jumped = true
                    }
                    game.advance(to: 100 + Double(frame)/60)
                    if game.ride.distance >= fork.exit + 1 { break }
                }
                let cut = game.ride
                precondition(jumped && cut.distance >= fork.exit && cut.reefs == 0 && cut.shortcuts == 1)
                precondition(cut.shortcutFlash > 0 && cut.shortcutAmber == 12 && cut.earned >= 13)
                precondition(cut.time < safe.time, "A successful shortcut should beat the safe route")
                game.pause()
                game.bankRun()
                game.bankRun()
                precondition(Journal.load(defaults).bank == bank + cut.haul)
            }

            precondition(course.wakes.count == 3 && Voyage.wakeInterval == 12 && Voyage.wakeBonus == 2)
            for wake in course.wakes {
                let x = wake.x(at: wake.start)
                var riding = approach(wake.start, x)
                var away = approach(wake.start, x < 0 ? Voyage.width : -Voyage.width)
                var airborne = riding
                precondition(airborne.jump())
                advance(&away, to: wake.start + 6)
                advance(&airborne, to: wake.start + 6)
                precondition(away.wakeMetres == 0 && airborne.wakeMetres == 0)
                advance(&riding, to: wake.start + 6)
                precondition(riding.speed > away.speed && riding.ridingWake)
                let barriers = course.marks.filter { $0.kind == .shelf && (wake.start...wake.end).contains($0.z) }
                while riding.distance < wake.end {
                    precondition(!riding.finished && riding.time < 10)
                    riding.steer(wake.x(at: min(wake.end, riding.distance + 5)))
                    if riding.shelfAhead { precondition(riding.jump()) }
                    let before = riding
                    _ = riding.step(dt, gear: gear)
                    let reward = Int(riding.wakeMetres / 12) * 2
                    precondition(riding.wakeAmber == reward)
                    if riding.passed == before.passed {
                        precondition(riding.earned - before.earned == reward - before.wakeAmber)
                    }
                }
                precondition(!riding.finished && riding.crash == nil && riding.shelvesCleared == barriers.count)
                precondition(riding.wakeMetres >= 24)
                let total = riding.wakeMetres
                advance(&riding, to: wake.end + 5)
                precondition(riding.wakeMetres == total)
            }
            crossChannels(level,defaults:defaults)
            print("PASS", level.title, "precision landings, three shortcut choices and three rideable wakes")
        }
    }
}

extension Checks {
    // Complete a whole crossing with starter gear and real key events sampled
    // every 100 ms. No repositioning between the fork, landing and wake tests.
    @MainActor static func crossChannels(_ level: Level, defaults: UserDefaults) {
        let game = Session(store:defaults, audible:false)
        game.book = Journal()
        game.select(level)
        var now = 500.0
        func frames(_ count: Int) {
            for _ in 0..<count {
                now += 1.0/60
                game.advance(to:now)
            }
        }
        frames(1)
        game.key(.space,down:true)
        frames(66)
        game.key(.space,down:false)
        var held: SurfKey?
        while game.screen == .riding && now < 620 {
            let ride = game.ride
            let next = ride.marks[ride.passed...].first { $0.kind == .current }
            var lane = next?.x ?? ride.x
            if let fork = ride.upcomingFork, fork.exit == next?.z {
                lane = fork.goldX
            } else if let wave = ride.activeWake {
                lane = wave.x(at:ride.distance+6)
            }
            let dx = lane-ride.x
            let key: SurfKey? = abs(dx) < 0.9 ? nil : dx < 0 ? .left : .right
            if key != held {
                if let held { game.key(held,down:false) }
                if let key { game.key(key,down:true) }
                held = key
            }
            if ride.shortcutJump || ride.shelfAhead || (ride.perfectCue && ride.upcomingFork == nil) {
                game.key(.space,down:true)
                game.key(.space,down:false)
            }
            frames(6)
        }
        let ride = game.ride
        precondition(game.screen == .logbook && ride.arrived && ride.reefs == 0 && ride.longest == 25, "\(level) meters \(ride.distance), impacts \(ride.reefs), chain \(ride.longest)")
        // A mandatory jump inside a wake costs up to 41 m of contact.
        let interrupted = ride.wakes.filter { wave in
            ride.marks.contains { $0.kind == .shelf && (wave.start...wave.end).contains($0.z) }
        }.count
        precondition(ride.perfectLandings > 0 && ride.shortcuts == 3 && ride.wakeMetres > 200-41*Double(interrupted),
                     "\(level) perfect \(ride.perfectLandings), cuts \(ride.shortcuts), wake \(ride.wakeMetres)")
        precondition(ride.shelvesCleared == level.barrierCount && ride.crash == nil)
        precondition(ride.shortcutAmber == 36 && game.book.bank == ride.haul)
        print("PASS",level.title,ride.perfectLandings,"perfect landings,",ride.shortcuts,"shortcuts,",
              Int(ride.wakeMetres),"wake metres, chain",ride.longest)
    }
}
