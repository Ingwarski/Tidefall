import Foundation

extension Checks {
    private struct LayoutSnapshot: Equatable {
        let obstacles: Set<SIMD2<Double>>
        let crossings: [Double]
        let species: [Int]
        let coins: Int

        init(_ ride: Voyage) {
            obstacles = Set(ride.marks.filter { $0.kind == .reef || $0.kind == .shelf }
                .map { SIMD2($0.x,$0.z) })
            crossings = ride.wakes.map(\.crossing)
            species = ride.wakes.map(\.species)
            coins = ride.marks.filter { $0.kind == .coin }.count
        }
    }

    @MainActor static func layoutChecks(_ defaults: UserDefaults) {
        precondition(Array(CourseLayout.variants) == Array(0..<8))
        var layouts = [Level:[LayoutSnapshot]]()
        for level in Level.allCases {
            var variants = [LayoutSnapshot]()
            for index in CourseLayout.variants {
                var ride = Voyage(level:level)
                ride.launch(1,gear:Journal(),pattern:0,variant:index)
                let context = "\(level.title) layout \(index)"
                let snapshot = LayoutSnapshot(ride)
                let marks = ride.marks
                let barriers = marks.filter { $0.kind == .shelf }
                let trails = Dictionary(grouping:marks.filter { $0.kind == .coin },by:\.trailCenter)
                precondition(ride.variant == index && marks.contains { $0.kind == .reef },context)
                precondition(zip(marks,marks.dropFirst()).allSatisfy { $0.z <= $1.z },context)
                precondition(barriers.count == level.barrierCount && snapshot.coins > 0,context)
                for wall in barriers {
                    let indices = trails[wall.z]?.map(\.coinIndex)
                    precondition(indices == Array(Voyage.coinHeights.indices),context)
                }
                // A shifted gate must also leave a board-width passage
                // along the line to the crystal inside each cave.
                for rock in marks where rock.kind == .reef {
                    let cave = Passage.current(level,at:rock.z)
                    if (cave.entry..<cave.exit).contains(rock.z) {
                        let gap = abs(rock.x-cave.center(at:rock.z)) - rock.size
                        precondition(gap >= Wake.boardRadius + 0.4,context)
                    }
                }
                precondition(snapshot.species.sorted() == [0,1,2] && Set(snapshot.crossings).count == 3,context)
                for prior in variants {
                    precondition(snapshot.coins == prior.coins,context)
                    precondition(snapshot.obstacles.isDisjoint(with:prior.obstacles),context)
                    precondition(Set(snapshot.crossings).isDisjoint(with:prior.crossings),context)
                }
                if index != 0 { shiftedContacts(ride,context:context) }
                variants.append(snapshot)
            }
            layouts[level] = variants
        }

        // Each pass revisits the same course twice, then switches harbors.
        // Recreate the session for the last pass to exercise saved history.
        var draws = 0
        var game = Session(store:defaults,audible:false) { prior in
            draws += 1
            return CourseLayout.draw(after:prior)
        }
        var last = [Level:Int]()
        for pass in 0..<3 {
            if pass == 2 { game = Session(store:defaults,audible:false) }
            for level in Level.allCases {
                let key = "tidefall.course.v1.\(level.rawValue)"
                func saved() -> Int? { defaults.object(forKey:key) as? Int }
                game.select(level)
                for _ in 0..<2 {
                    let before = saved(), drawCount = draws
                    if let prior = last[level] { precondition(before == prior,level.title) }
                    game.beginDraw()
                    precondition(game.screen == .drawing && saved() == before,level.title)
                    game.cancelDraw()
                    precondition(game.screen == .harbor && saved() == before && draws == drawCount,level.title)
                    game.accessibleLaunch()
                    let index = game.ride.variant
                    precondition(game.ride.level == level && saved() == index && index != before,level.title)
                    if pass < 2 { precondition(draws == drawCount+1,level.title) }
                    let expected = layouts[level]![index]
                    if let prior = last[level] {
                        let old = layouts[level]![prior]
                        precondition(zip(old.species,expected.species).allSatisfy { $0 != $1 },level.title)
                    }
                    precondition(LayoutSnapshot(game.ride) == expected,level.title)
                    game.pause()
                    precondition(game.screen == .paused && saved() == index,level.title)
                    game.resume()
                    game.advance(to:10)
                    game.advance(to:10.05)
                    precondition(game.screen == .riding && game.ride.distance > 0 && game.ride.variant == index,level.title)
                    precondition(LayoutSnapshot(game.ride) == expected && saved() == index,level.title)
                    game.pause()
                    game.bankRun()
                    game.continueRide()
                    last[level] = index
                }
            }
        }
        print("PASS eight layouts per course, shifted contacts, synchronized barriers and coins, retries, cancel, pause and relaunch")
    }

    // Approach the selected geometry one physics step before its actual plane.
    private static func shiftedContacts(_ ride: Voyage, context: String) {
        func hit(_ cause: Crash, _ z: Double, _ x: Double) {
            var probe = ride
            probe.vertical = 0
            probe.distance = z-0.05
            probe.passed = probe.marks.prefix { $0.z <= probe.distance }.count
            probe.x = min(Voyage.width,max(-Voyage.width,x))
            probe.steer(probe.x)
            if cause == .animal { precondition(probe.animalWarning?.crossing == z,context) }
            let signals = probe.step(1.0/120,gear:ride.rig)
            precondition(signals.contains(.rock) && probe.crash == cause && probe.distance == z,
                         "\(context) expected \(cause) at \(x), \(z)")
        }
        for mark in ride.marks where mark.kind == .reef || mark.kind == .shelf {
            precondition(abs(mark.x) < Voyage.width+mark.size+0.36,context)
            hit(mark.kind == .reef ? .reef : .barrier,mark.z,mark.x)
        }
        for wave in ride.wakes { hit(.animal,wave.crossing,wave.tail + wave.direction*2) }
    }
}
