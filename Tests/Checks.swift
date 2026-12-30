import Foundation
import AVFoundation

@main
struct Checks {
    static func cross(_ charge: Double, _ book: Journal, following: Bool) -> Voyage {
        var game = Voyage()
        game.launch(charge,gear:book,variant:0)
        var seen = Set<Int>()
        var ticks = 0
        while !game.finished {
            if following, let turn = game.marks[game.passed...].first(where: { $0.kind == .current }) {
                game.steer(turn.x)
            }
            let prior = game.distance
            _ = game.step(1.0/120,gear:book)
            seen.insert(game.zone)
            precondition(game.distance >= prior && game.distance <= Voyage.goal && game.speed <= 38)
            precondition(abs(game.x) <= Voyage.width && game.altitude >= 0)
            ticks += 1
            precondition(ticks < 120*160)
        }
        print("charge",charge,"steering",following,"gear",book.rig,"distance",Int(game.distance),
              "amber",game.haul,"zones",seen.sorted(),"best chain",game.longest,"impacts",game.reefs)
        let total = game.haul
        precondition(game.step(1.0/120,gear:book).isEmpty && game.haul == total)
        return game
    }
    static func savedProgress(_ defaults: UserDefaults) {
        var b = Journal()
        precondition(!b.buy(.board))
        precondition(Gear.allCases.count == 18)
        b.bank = 4000
        for rig in Gear.allCases {
            for _ in 1...4 { precondition(b.buy(rig)) }
            precondition(!b.buy(rig))
        }
        precondition(b.bank == 4000 - 18*(12+30+55+85))
        b.save(defaults)
        precondition(Journal.load(defaults) == b)
        b.rig = []
        b.save(defaults)
        precondition(Journal.load(defaults) == Journal())
        defaults.set(Data("unreadable".utf8), forKey:"tidefall.v1")
        precondition(Journal.load(defaults) == Journal())
    }
    static func physics() {
        let b = Journal()
        precondition(Voyage.tension(0) == 0 && Voyage.tension(1.1) == 1 && Voyage.tension(2.4) == 0)
        let low = cross(0,b,following:false)
        let full = cross(1,b,following:false)
        let skilled = cross(1,b,following:true)
        var pro = b
        pro.rig[0...2] = [4,4,4]
        let equipped = cross(1,pro,following:false)
        let equippedSkilled = cross(1,pro,following:true)
        let reefs = Voyage().marks.filter { $0.kind == .reef }
        // Straight runs all end at the same rock. Compare the time needed to
        // reach it, so charge and launch upgrades still have to improve speed.
        for run in [low,full,equipped] {
            precondition(run.finished && !run.arrived && run.crash == .reef && run.speed == 0)
            precondition(run.reefs == 1 && abs(run.distance - reefs[0].z) < 0.33)
        }
        precondition(low.time > full.time && full.time > equipped.time)
        precondition(skilled.arrived && skilled.longest == 25 && skilled.reefs == 0)
        precondition(equippedSkilled.arrived && equippedSkilled.reefs == 0)
        for (first,second) in zip(reefs,reefs.dropFirst()) where second.z-first.z < 10 {
            precondition(abs(first.x-second.x) > first.size+second.size+0.72)
        }
        var surface = Voyage()
        surface.launch(1,gear:b,variant:0)
        surface.steer(-20)
        precondition(surface.target == -Voyage.width)
        surface.steer(0)
        for _ in 0..<1200 {
            if surface.finished || surface.distance >= 125 { break }
            _ = surface.step(1.0/120,gear:b)
        }
        precondition(surface.distance >= 125 && !surface.finished)
        precondition(surface.jumpWindow)
        var steeredClear = surface
        steeredClear.x = 5
        precondition(!steeredClear.jumpWindow)
        var slowing = surface
        slowing.distance = 133.7
        slowing.speed = 4.1
        precondition(!slowing.jumpWindow, "The jump itself would end this slow ride")
        var flying = surface
        precondition(flying.jump() && !flying.jump())
        for _ in 0..<150 {
            _ = surface.step(1.0/120,gear:b)
            _ = flying.step(1.0/120,gear:b)
        }
        precondition(surface.crash == .reef && surface.finished && surface.speed == 0)
        precondition(!flying.finished && flying.crash == nil && flying.distance > surface.distance)
        precondition(surface.reefs == 1 && flying.reefs == 0 && flying.altitude == 0)
        precondition(flying.speed > surface.speed && flying.clearance > 0 && surface.clearance == 0)
        var tracker = Voyage()
        for (d, name, remaining) in [(0.0,"Thunder Arch",500), (499.9,"Thunder Arch",1),
                                     (500,"Ember Reach",500), (1000,"Finish",500), (1500,"Finish",0)] {
            tracker.distance = d
            precondition(tracker.nextShore == name && tracker.metresToNext == remaining)
        }
        print("PASS reef warning, jump confirmation and distance to the next coast")
        print("PASS power, finish, gear, current chains, fatal reefs, jump timing and landing")
    }
    @MainActor static func controls(_ defaults: UserDefaults) {
        let s = Session(store:defaults,audible:false)
        var time = 100.0
        func frames(_ n:Int) {
            for _ in 0..<n { time += 1/60.0; s.advance(to:time) }
        }
        s.beginDraw()
        frames(20)
        s.active(false)
        precondition(s.screen == .harbor && s.tension == 0)
        s.active(true)
        s.beginDraw()
        frames(68)
        precondition(s.tension == 1)
        s.release()
        frames(100)
        precondition(s.screen == .riding && s.ride.distance > 40)
        precondition(s.ride.altitude == 0)
        s.drag(offset:3,up:false)
        s.endDrag(tap:false)
        s.drag(offset:0.02,up:false)
        s.endDrag(tap:true)
        precondition(s.ride.target == 3 && s.ride.vertical > 0)
        frames(10)
        precondition(s.ride.altitude > 0 && s.ride.x > 0)
        s.active(false)
        precondition(s.screen == .paused)
        let d = s.ride.distance
        frames(120)
        s.active(true)
        frames(10)
        precondition(d == s.ride.distance)
        s.show(.settings)
        s.toggle(\.music)
        s.back()
        s.resume()
        frames(60)
        precondition(s.ride.distance > d)
        s.pause()
        s.bankRun()
        let credit = s.book.bank
        s.bankRun()
        precondition(s.screen == .logbook && s.book.bank == credit && credit > 0)
        s.harbor()
        s.accessibleLaunch()
        precondition(s.ride.speed == 29)
        for _ in 0..<6000 where s.screen == .riding {
            if let next = s.ride.marks[s.ride.passed...].first(where: { $0.kind == .current }) {
                s.steer(next.x)
            }
            frames(1)
        }
        precondition(s.ride.arrived && s.screen == .logbook && s.book.passages == 1)
        let balance = s.book.bank
        s.show(.outfitter)
        s.buy(.sling)
        s.back()
        precondition(s.screen == .logbook && s.book.bank == balance-12)
        s.harbor()
        s.accessibleLaunch()
        frames(75)
        precondition(s.ride.altitude == 0)
        s.drag(offset:4,up:true)
        precondition(s.ride.vertical > 0 && s.ride.target == 4)
        s.endDrag(tap:false)
        let restored = Session(store:defaults,audible:false)
        precondition(restored.book == s.book && !restored.book.music && restored.book.best == 1500)
        print("PASS touch handlers, interrupted charge, pause, end once, replay, finish, purchase and relaunch")
    }
    static func acousticCheck() {
        let clips = Resonance.frequencies.map(Resonance.key) + Resonance.Sound.allCases.map(Resonance.effect)
        for clip in clips {
            let samples = UnsafeBufferPointer(start:clip.floatChannelData![0], count:Int(clip.frameLength))
            precondition(samples.first == 0 && samples.last == 0)
            precondition(samples.allSatisfy({$0.isFinite && abs($0) < 1}))
            precondition(samples.contains(where:{abs($0) > 0.025}))
        }
        print("PASS",clips.count,"instrument and effect buffers with bounded signal and clean endpoints")
        let score = TideScore()
        let bars = [4,8,8,16]
        precondition(score.layers.count == bars.count)
        var ride = Voyage()
        ride.launch(1,gear:Journal(),variant:0)
        let harbor = TideScore.mix(ride,sailing:false)
        let riding = TideScore.mix(ride,sailing:true)
        ride.distance = 230
        ride.enteredCaves.insert(0)
        let inside = TideScore.mix(ride,sailing:true)
        precondition(riding.x > harbor.x && riding.y > harbor.y && inside.x < riding.x)
        precondition(inside.z > riding.z && inside.w > riding.w)
        for (layer,count) in zip(score.layers,bars) {
            precondition(layer.format.channelCount == 2 && layer.format.sampleRate == Resonance.rate)
            precondition(Int(layer.frameLength) == count*4*TideScore.beat)
            for ch in 0..<2 {
                let pcm = UnsafeBufferPointer(start:layer.floatChannelData![ch],count:Int(layer.frameLength))
                precondition(pcm.allSatisfy { $0.isFinite && abs($0) < 1 })
                precondition(pcm.contains { abs($0) > 0.05 })
                precondition(abs(pcm.first!-pcm.last!) < 0.012)
            }
        }
        // All volumes are nonnegative and at most one. Check the peak with
        // any combination of layer gains, including midway through a fade.
        for channel in 0..<2 {
            let channels = score.layers.map { $0.floatChannelData![channel] }
            let lengths = score.layers.map { Int($0.frameLength) }
            var peak: Float = 0
            for i in 0..<lengths.max()! {
                var bound: Float = 0
                for j in 0..<channels.count { bound += abs(channels[j][i % lengths[j]]) }
                peak = max(peak,bound)
            }
            precondition(peak < 1)
        }
        print("PASS four synchronized stereo layers, loop boundaries, mix headroom and cave transition")
    }
    @MainActor static func main() {
        setbuf(stdout,nil)
        let suite = "Tidefall.Test.\(UUID().uuidString)"
        let isolated = UserDefaults(suiteName:suite)!
        defer { isolated.removePersistentDomain(forName:suite) }
        physics()
        savedProgress(isolated)
        boardChecks()
        controls(isolated)
        isolated.removePersistentDomain(forName:suite)
        keyboard(isolated)
        isolated.removePersistentDomain(forName:suite)
        ice(isolated)
        isolated.removePersistentDomain(forName:suite)
        air(isolated)
        isolated.removePersistentDomain(forName:suite)
        surf(isolated)
        isolated.removePersistentDomain(forName:suite)
        layoutChecks(isolated)
        isolated.removePersistentDomain(forName:suite)
        speedRides(isolated)
        isolated.removePersistentDomain(forName:suite)
        crashes(isolated)
        icefallChecks(isolated)
        isolated.removePersistentDomain(forName:suite)
        perilChecks()
        ghostChecks(isolated)
        isolated.removePersistentDomain(forName:suite)
        legendChecks(isolated)
        isolated.removePersistentDomain(forName:suite)
        passageChecks(isolated)
        isolated.removePersistentDomain(forName:suite)
        let six = #"{"bank":369,"best":1422,"iceBest":1104,"lastLevel":2,"passages":7,"rig":[1,2,3,4,2,1],"music":false,"effects":true,"haptics":false}"#
        isolated.set(Data(six.utf8),forKey:"tidefall.v1")
        var expanded = Journal.load(isolated)
        precondition(expanded.rig == [1,2,3,4,2,1] + Array(repeating:0,count:12))
        precondition(expanded.best == 1422 && expanded.iceBest == 1104 && expanded.passages == 7 && expanded.lastLevel == .ice)
        precondition(!expanded.music && expanded.effects && !expanded.haptics && expanded.bank == 369)
        precondition(expanded.buy(.crest))
        expanded.save(isolated)
        precondition(Journal.load(isolated) == expanded)
        let oldIce = #"{"bank":150,"best":1500,"iceBest":874,"lastLevel":2,"passages":5,"rig":[4,3,2],"music":true,"effects":false,"haptics":false}"#
        isolated.set(Data(oldIce.utf8), forKey:"tidefall.v1")
        let migrated = Session(store:isolated,audible:false)
        precondition(migrated.ride.level == .ice && migrated.best(for:.ice) == 874)
        precondition(migrated.book.best == 1500 && migrated.book.passages == 5)
        migrated.show(.outfitter)
        migrated.buy(.guardRails)
        let saved = Journal.load(isolated)
        precondition(saved.bank == 138 && saved.rig == [4,3,2,0,0,1] + Array(repeating:0,count:12) && !saved.effects && !saved.haptics)
        let legacy = #"{"bank":215,"best":912,"passages":0,"rig":[1,2,0],"music":false,"effects":true,"haptics":false}"#
        isolated.set(Data(legacy.utf8), forKey:"tidefall.v1")
        let upgraded = Session(store:isolated,audible:false)
        precondition(upgraded.ride.level == .coast && upgraded.best(for:.coast) == 912)
        upgraded.select(.ice)
        let fresh = Session(store:isolated,audible:false)
        precondition(fresh.best(for:.ice) == 0 && fresh.best(for:.coast) == 912)
        precondition(fresh.book.bank == 215 && fresh.book.rig == [1,2,0] + Array(repeating:0,count:15) && !fresh.book.music && !fresh.book.haptics)
        print("PASS preserving original journal and preferences through a level change")
        acousticCheck()
    }
}
