import Foundation

extension Checks {
    @MainActor static func legendChecks(_ defaults: UserDefaults) {
        let keys = ["tidefall.v1","tidefall.ghost.v1.1.day","tidefall.ghost.v1.1.night"]
        let saved = keys.map { defaults.object(forKey:$0) }
        for key in keys { defaults.removeObject(forKey:key) }
        defer { for (key,value) in zip(keys,saved) { defaults.set(value,forKey:key) } }

        var book = Journal()
        precondition(Mission.allCases.map { $0.bonus } == [40,60,80])
        precondition(book.legend == .classic && book.equip(.classic))
        for (board,cost) in [(Legend.surge,350),(.kestrel,550),(.lantern,750)] {
            book.bank = cost-1
            precondition(!book.equip(board) && book.bank == cost-1 && !book.owns(board))
            book.bank += 1
            precondition(book.equip(board) && book.bank == 0 && book.legend == board)
            precondition(book.equip(.classic) && book.equip(board) && book.bank == 0)
        }
        for level in Level.allCases {
            var run = Voyage(level:level)
            run.distance = Voyage.goal-1
            run.trickCount = 2
            precondition(book.award(run).isEmpty)
            run.distance = Voyage.goal
            run.trickCount = 3
            precondition(book.award(run) == [.finish,.aerial])
            if level.rawValue == 4 {
                precondition(book.stampCount == 11 && !book.equip(.eclipse) && book.legend == .lantern)
            }
            run.crystals.insert(1)
            precondition(book.award(run) == [.treasure] && book.award(run).isEmpty)
            if level.rawValue == 4 {
                precondition(book.stampCount == 12 && book.equip(.eclipse) && book.bank == 0)
            }
        }
        precondition(book.stampCount == 30)
        book.record(1500,for:.coast)
        for board in Legend.allCases {
            precondition(book.equip(board))
            for night in [false,true] {
                book.collection.moonlight = night
                book.save(defaults)
                precondition(Journal.load(defaults) == book)
                legendPowers(Journal.load(defaults),board:board,night:night)
            }
        }
        print("PASS all 30 mission stamps, 12-stamp unlock, board purchases and day/night powers")

        let legacy = #"{"bank":215,"best":1500,"iceBest":1499,"passages":1,"rig":[1,2,0],"music":false,"effects":true,"haptics":false}"#
        defaults.set(Data(legacy.utf8),forKey:keys[0])
        let old = Session(store:defaults,audible:false)
        precondition(old.book.stampCount == 1 && old.book.completed(.finish,on:.coast))
        precondition(old.book.bank == 215 && old.book.rank(.board) == 2 && !old.book.music)
        old.accessibleLaunch()
        old.ride.distance = Voyage.goal
        old.bankRun()
        precondition(old.ride.stamps.isEmpty && old.ride.earned == 0 && old.book.bank == 215+old.ride.haul)
        precondition(Journal.load(defaults) == old.book)
        defaults.removeObject(forKey:keys[0])
        clubControls(defaults)
    }

    private static func legendPowers(_ gear: Journal, board: Legend, night: Bool) {
        let eclipse = board == .eclipse && night
        let surge = board == .surge || eclipse
        let kestrel = board == .kestrel || eclipse
        let lantern = board == .lantern || eclipse
        let dt = 1.0/120
        func start(_ z: Double, _ x: Double) -> Voyage {
            var v = Voyage()
            v.launch(1,gear:gear,variant:0)
            precondition(v.board == board && v.night == night)
            v.distance = z
            v.passed = v.marks.prefix { $0.z <= z }.count
            v.x = x
            v.steer(x)
            v.speed = 24
            v.vertical = 0
            return v
        }

        let wave = Voyage().wakes[0]
        func pass(_ gap: Double) -> Voyage {
            start(wave.crossing-0.05,wave.tail-wave.direction*(Wake.boardRadius+gap))
        }
        let wide = pass(1.1)
        var airborne = pass(0.5)
        airborne.altitude = 1
        for var v in [wide,airborne] {
            _ = v.step(dt,gear:gear)
            precondition(!v.finished && v.nearMisses == 0 && v.earned == 0)
        }
        var close = pass(0.5)
        precondition(close.step(dt,gear:gear).contains(.shortcut))
        precondition(close.nearMisses == 1 && close.earned == (surge ? 24 : 12))
        precondition(close.charged == !surge && (close.speed > 28) == surge && (close.burstTime > 0) == surge)
        _ = close.step(dt,gear:gear)
        precondition(close.nearMisses == 1)
        let next = close.wakes[1]
        close.distance = next.crossing-0.05
        close.passed = close.marks.prefix { $0.z <= close.distance }.count
        close.x = next.tail-next.direction*(Wake.boardRadius+0.5)
        close.steer(close.x)
        _ = close.step(dt,gear:gear)
        precondition(close.nearMisses == 2 && !close.charged && close.speed > 28 && close.burstTime > 0)
        precondition(close.earned == (surge ? 48 : 24))

        var jump = start(0,6)
        var late = jump
        precondition(late.jump())
        for _ in 0..<90 { _ = late.step(dt,gear:gear) }
        precondition(late.jumping && !late.perform(.flip))
        precondition(!jump.perform(.flip) && jump.jump() && jump.perform(.flip) && !jump.perform(.grab))
        for _ in 0..<120 { _ = jump.step(dt,gear:gear) }
        precondition(jump.jumping && jump.trickProgress > 0.8 && jump.trickCount == 0 && jump.earned == 0)
        for _ in 0..<20 { _ = jump.step(dt,gear:gear) }
        precondition(!jump.jumping && jump.trick == nil && jump.trickCount == 1)
        precondition(jump.earned == (kestrel ? 20 : 10) && (jump.speed > 26) == kestrel)
        let reef = Voyage().marks.first { $0.kind == .reef }!
        var crash = start(reef.z-0.05,reef.x)
        precondition(crash.jump() && crash.perform(.grab))
        _ = crash.step(dt,gear:gear)
        precondition(crash.crash == .reef && crash.trickCount == 0 && crash.earned == 0 && !crash.canTrick)

        let cave = Passage(.coast,index:1)
        var edge = start(cave.entry-0.05,cave.mouth+2.2)
        _ = edge.step(dt,gear:gear)
        precondition(edge.enteredCave == lantern)
        var tunnel = start(cave.entry-70,cave.mouth)
        precondition(tunnel.caveVisible == lantern)
        tunnel = start(cave.entry-0.05,cave.mouth)
        precondition(tunnel.caveVisible && tunnel.step(dt,gear:gear).contains(.breach) && tunnel.underground)
        var crystals = 0
        for _ in 0..<600 {
            tunnel.steer(cave.center(at:tunnel.distance+4))
            let before = tunnel.earned
            let signals = tunnel.step(dt,gear:gear)
            if signals.contains(.purchase) {
                crystals += 1
                // The last ordinary amber on the bend can share the crystal's plane.
                let amber = signals.filter { $0 == .amber }.count
                precondition(tunnel.earned-before-amber == (lantern ? 120 : 60))
            }
            if tunnel.distance >= cave.exit || tunnel.finished { break }
        }
        precondition(tunnel.distance >= cave.exit && !tunnel.underground && tunnel.treasure && crystals == 1)
    }

    @MainActor private static func clubControls(_ defaults: UserDefaults) {
        var s = Session(store:defaults,audible:false)
        func tap(_ key: SurfKey) {
            precondition(s.key(key,down:true) && s.key(key,down:false))
        }
        tap(.n)
        tap(.r)
        precondition(!s.ride.night && !s.book.collection.moonlight && s.rival == nil && s.book.collection.ghost)
        s.book.bank = 350
        tap(.b)
        precondition(s.screen == .club && s.selectedBoard == .classic && s.clubTab == 0)
        tap(.d)
        precondition(s.clubTab == 1 && !s.key(.enter,down:true))
        tap(.a)
        tap(.right)
        precondition(s.clubTab == 0 && s.selectedBoard == .surge)
        tap(.enter)
        tap(.escape)
        precondition(s.screen == .harbor && s.book.bank == 0 && s.ride.board == .surge)
        precondition(Journal.load(defaults) == s.book)

        var now = 10.0
        func frame() {
            now += 1.0/60
            s.advance(to:now)
        }
        frame()
        s.accessibleLaunch()
        for _ in 0..<6000 where s.screen == .riding {
            if let next = s.ride.marks[s.ride.passed...].first(where:{ $0.kind == .current }) {
                s.steer(next.x)
            }
            frame()
        }
        precondition(s.screen == .logbook && s.ride.arrived && s.ride.newBestTime)
        precondition(s.ride.stamps == [.finish] && s.book.bank == s.ride.haul)
        tap(.b)
        tap(.escape)
        precondition(s.screen == .logbook)
        s.harbor()
        precondition(s.canRideAtNight && s.rival != nil)
        tap(.n)
        precondition(s.ride.night && s.rival == nil && Journal.load(defaults).collection.moonlight)
        s.select(.ice)
        precondition(!s.ride.night && !s.canRideAtNight)
        s.select(.coast)
        precondition(s.ride.night)
        tap(.n)
        tap(.r)
        precondition(!s.book.collection.ghost && !Journal.load(defaults).collection.ghost)

        for replay in [false,true] {
            s = Session(store:defaults,audible:false)
            precondition(s.rival != nil && s.book.legend == .surge && !s.ride.night)
            if replay { tap(.r) }
            frame()
            s.accessibleLaunch()
            for _ in 0..<60 { frame() }
            precondition((s.ride.ghost != nil) == replay && (s.ride.split != nil) == replay)
            for (key,move) in [(SurfKey.j,Trick.spin),(.k,.flip),(.l,.grab)] {
                tap(.space)
                tap(key)
                precondition(s.ride.trick == move)
                for _ in 0..<66 { frame() }
            }
            precondition(s.ride.trickCount == 3)
            // The cave crossing is exercised above. Isolate banking and retry here.
            s.ride.crystals.insert(1)
            let before = s.book.bank, base = s.ride.haul
            s.pause()
            s.bankRun()
            s.bankRun()
            precondition(s.ride.stamps == (replay ? [] : [.aerial,.treasure]))
            precondition(s.book.bank == before + base + (replay ? 0 : 140))
            precondition(s.book.stampCount == 3 && Journal.load(defaults) == s.book)
        }
        print("PASS imported finishes, keyboard club, night gating, ghost toggle, tricks and one-time awards")
    }
}
