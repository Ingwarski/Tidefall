import Foundation

extension Checks {
    static func boardChecks() {
        let suite = "Tidefall.Board.\(UUID().uuidString)"
        let store = UserDefaults(suiteName:suite)!
        defer { store.removePersistentDomain(forName:suite) }
        var book = Journal()
        book.bank = 4000
        let names = ["Driftwood","Jade","Copper","Sapphire","Sunfire"]
        precondition(book.boardTier == 0 && book.boardName == names[0])
        precondition(book.boardProgress == "0/1 ranks to Jade")
        var purchases = 0
        for item in Gear.allCases {
            for _ in 1...4 {
                precondition(book.buy(item))
                purchases += 1
                let tier = purchases >= 40 ? 4 : purchases >= 20 ? 3 : purchases >= 8 ? 2 : 1
                precondition(book.boardTier == tier && book.boardName == names[tier])
            }
        }
        precondition(book.boardProgress == "72/72 ranks")
        precondition(purchases == 72 && Level.allCases.count == 10)
        for level in Level.allCases {
            precondition(book.best(for:level) == 0)
            let best = level.rawValue * 140
            book.record(best,for:level)
            book.record(best - 1,for:level)
        }
        book.lastLevel = .comet
        book.save(store)
        let saved = Journal.load(store)
        precondition(saved == book)
        for level in Level.allCases { precondition(saved.best(for:level) == level.rawValue * 140) }
        print("PASS all 72 purchases, five board finishes and ten independent records after reload")

        // Equip one part at a time. Launch first to install the real board, then
        // start on the surface just upstream of the feature under test.
        func run(_ item: Gear, _ rank: Int, _ z: Double, _ x: Double = 0, level: Level = .coast) -> Voyage {
            var gear = Journal()
            gear.bank = 200
            for _ in 0..<rank { precondition(gear.buy(item)) }
            var v = Voyage(level:level)
            v.launch(1,gear:gear,variant:0)
            v.vertical = 0
            v.distance = z
            v.passed = v.marks.prefix { $0.z <= z }.count
            v.x = x
            v.steer(x)
            return v
        }
        func advance(_ v: inout Voyage, to end: Double) {
            let gear = v.rig
            while v.distance < end {
                precondition(!v.finished && v.time < 5)
                _ = v.step(1.0/120,gear:gear)
            }
        }
        func turnCost(_ rank: Int) -> Double {
            var straight = run(.keel,rank,0)
            var turning = straight
            turning.steer(5)
            advance(&straight,to:0.1)
            advance(&turning,to:0.1)
            precondition(turning.lateral > 0 && straight.speed > turning.speed)
            return straight.speed - turning.speed
        }
        var pad = run(.booster,0,49.9)
        advance(&pad,to:50)
        let drag = turnCost(0)
        let wake = Voyage().wakes[1] // Mid-channel, with room to test the widest foil.
        for rank in 1...4 {
            // Probe halfway across the extra reach of exactly one rank.
            let edge = Double(rank) - 0.5
            for test in [rank - 1, rank] {
                let inside = test == rank
                var trim = run(.trimmer,test,49,Level.coast.currentRadius + 0.3*edge)
                advance(&trim,to:51)
                precondition(trim.chain == (inside ? 1 : 0))
                var grip = run(.grip,test,19,Voyage.landingWidth + 0.25*edge)
                precondition(grip.perfectCue == inside && grip.jump())
                advance(&grip,to:53)
                precondition(grip.perfectLandings == (inside ? 1 : 0))
                // Hydrofoils extend the open side of the wake. The animal
                // occupies its opposite edge until the board passes it.
                var foil = run(.foil,test,wake.start,wake.from - wake.direction*(Wake.halfWidth + 0.35*edge))
                advance(&foil,to:wake.start + 6)
                precondition(inside ? foil.wakeMetres >= 6 : foil.wakeMetres == 0)
            }
        }
        for level in Level.allCases {
            for rank in 0...4 {
                let edge = run(.grip,rank,19,level:level).aimWidth
                var centered = run(.grip,rank,19,edge,level:level)
                precondition(edge <= centered.currentRadius && centered.perfectCue && centered.jump())
                advance(&centered,to:53)
                precondition(centered.perfectLandings == 1 && centered.chain == 1)
                let wide = run(.grip,rank,19,edge+0.01,level:level)
                precondition(!wide.perfectCue)
            }
        }
        for rank in 0...4 {
            let loss = 1 - Double(rank)*0.2
            precondition(abs(turnCost(rank) - drag*loss) < 1e-10)
            var wax = run(.wax,rank,0)
            let speed = wax.speed
            precondition(wax.jump() && abs(speed - wax.speed - 0.65*loss) < 1e-10)
            var boost = run(.booster,rank,49.9)
            advance(&boost,to:50)
            precondition(boost.chain == 1 && abs(boost.speed - pad.speed - 0.5*Double(rank)) < 1e-10)

            var row = run(.etching,rank,57,1)
            precondition(row.jump())
            advance(&row,to:81)
            precondition(row.completeTrails == 1 && row.coinAmber == 10 + rank)
            precondition(row.earned == row.coinAmber && row.lastTrailAmber == row.earned)
            var partial = run(.etching,rank,65,1)
            precondition(partial.jump())
            advance(&partial,to:81)
            precondition((1...4).contains(partial.lastCoins) && partial.completeTrails == 0)
            precondition(partial.earned == 2*partial.lastCoins && partial.lastTrailAmber == partial.earned)

            var barrier = run(.braces,rank,245,3,level:.ice)
            precondition(barrier.jump())
            advance(&barrier,to:261)
            precondition(barrier.shelvesCleared == 1 && barrier.earned == 5 + rank)
            let fork = Voyage().forks[0]
            var gold = run(.rudder,rank,fork.rockZ - 15,fork.goldX)
            precondition(gold.shortcutJump && gold.jump())
            advance(&gold,to:fork.exit + 1)
            precondition(gold.shortcuts == 1 && gold.shortcutAmber == 12 + 2*rank)
            precondition(gold.earned == gold.shortcutAmber + 1)
            var scoop = run(.collector,rank,wake.start,wake.from)
            advance(&scoop,to:wake.start + 11)
            precondition(scoop.wakeAmber == 0 && scoop.earned == 0)
            advance(&scoop,to:wake.start + 13)
            precondition(scoop.wakeAmber == 2 + rank && scoop.earned == scoop.wakeAmber + 1)
            var charm = run(.charm,rank,19)
            precondition(charm.jump())
            advance(&charm,to:53)
            // Two amber pickups precede this first current.
            precondition(charm.perfectLandings == 1 && charm.earned == 2 + 1 + 2*rank)
            var crest = run(.crest,rank,Voyage.goal - 1)
            let before = crest.haul
            precondition(before == 33)
            advance(&crest,to:Voyage.goal)
            precondition(crest.arrived && crest.finished && crest.haul - before == 25 + 5*rank)
        }
        print("PASS individual handling and reward effects for all ranks of the twelve new board parts")
    }
}
