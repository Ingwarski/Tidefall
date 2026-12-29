import Foundation

extension Checks {
    static func ghostChecks(_ defaults: UserDefaults) {
        let day = "tidefall.ghost.v1.1.day"
        let keys = [day,"tidefall.ghost.v1.1.night","tidefall.ghost.v1.2.day"]
        let saved = keys.map { defaults.object(forKey:$0) }
        for key in keys { defaults.removeObject(forKey:key) }
        defer { for (key,value) in zip(keys,saved) { defaults.set(value,forKey:key) } }

        func replay(_ night: Bool = false) -> GhostTrace? {
            GhostTrace.load(.coast,night:night,from:defaults)
        }
        func crossing(_ rank: Int) -> (Voyage,GhostTrace) {
            var gear = Journal()
            gear.rig = Array(repeating:rank,count:Gear.allCases.count)
            var ride = Voyage(), trace = GhostTrace()
            ride.launch(1,gear:gear)
            var ticks = 0
            // Omit the explicit launch frame. The first advance still captures
            // the starting point, even at variable rendering cadence.
            while !ride.finished {
                if let next = ride.marks[ride.passed...].first(where:{ $0.kind == .current }) {
                    ride.steer(next.x)
                }
                _ = ride.step(1.0/120,gear:gear)
                ticks += 1
                if rank == 0 || ticks % 23 == 11 || ticks % 23 == 0 || ride.finished {
                    trace.record(ride)
                    trace.record(ride) // repeated render of the same physics tick
                }
                if ticks == 120 {
                    precondition(!trace.saveIfFaster(ride,night:false,to:defaults))
                }
                precondition(ticks < 120*120)
            }
            precondition(ride.arrived && abs(trace.time-ride.time) < 1e-8)
            return (ride,trace)
        }
        let empty = GhostTrace()
        precondition(empty.sample(at:0) == nil && empty.lead(at:10,time:2) == 0 && replay() == nil)
        let (slow,first) = crossing(0)
        precondition(first.saveIfFaster(slow,night:false,to:defaults))
        precondition(!first.saveIfFaster(slow,night:false,to:defaults))
        precondition(replay(true) == nil && GhostTrace.load(.ice,night:false,from:defaults) == nil)
        let track = replay()!
        precondition(track.time == first.time && track.sample(at:0)?.distance == 0)
        precondition(track.sample(at:slow.time)?.distance == Voyage.goal)
        precondition(track.sample(at:-0.01) == nil && track.sample(at:track.time+0.01) == nil)
        let half = track.sample(at:0.05)!, next = track.sample(at:0.1)!
        precondition(half.altitude > 0 && half.altitude*2 == next.altitude && half.distance*2 == next.distance)
        var turned = false
        for t in stride(from:0.0,to:track.time,by:0.037) {
            let pose = track.sample(at:t)!
            if abs(pose.x) > 2 { turned = true }
            precondition(abs(track.lead(at:pose.distance,time:t)) < 1e-8)
        }
        precondition(turned)
        precondition(track.lead(at:Voyage.goal,time:track.time-1) > 0)
        precondition(track.lead(at:Voyage.goal,time:track.time+1) < 0)
        precondition(first.saveIfFaster(slow,night:true,to:defaults))
        let (fast,second) = crossing(4)
        precondition(second.time < first.time && second.saveIfFaster(fast,night:false,to:defaults))
        precondition(!first.saveIfFaster(slow,night:false,to:defaults))
        precondition(replay()?.time == second.time && replay(true)?.time == first.time)

        let data = defaults.data(forKey:day)!
        precondition(data.count < 8192)
        var reversed = data
        reversed[16] = 0
        reversed[17] = 0
        var impossible = data
        impossible[13] = 255
        for broken in [Data(data.dropLast()),Data(data.dropLast(8)),reversed,impossible] {
            defaults.set(broken,forKey:day)
            precondition(replay() == nil && replay(true)?.time == first.time)
        }
        precondition(second.saveIfFaster(fast,night:false,to:defaults) && replay()?.time == second.time)
        print("PASS ghost replay, split signs, strict best times, night isolation and corrupt trace recovery")
    }
}
