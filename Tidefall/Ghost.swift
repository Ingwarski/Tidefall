import Foundation

struct GhostPose {
    let x, distance, altitude: Double
}

// Use race time, so pausing, menu time and render frame rate cannot move a rival.
// A sample stores four 16-bit values: physics tick, distance in 1/32 m, lateral
// position (offset by 8 m) and altitude in mm. A 45 s crossing uses about 3.6 KB.
struct GhostTrace {
    private struct Point: Equatable {
        let tick, z, x, y: UInt16
        var time: Double { Double(tick) / 120 }
        var distance: Double { Double(z) / 32 }
        static let origin = Point(tick:0,z:0,x:8000,y:0)
        static let goal = UInt16(Voyage.goal * 32)

        init(tick: UInt16, z: UInt16, x: UInt16, y: UInt16) {
            self.tick = tick
            self.z = z
            self.x = x
            self.y = y
        }
        init?(_ ride: Voyage) {
            guard (0...Double(UInt16.max)/120).contains(ride.time),
                  (0...Voyage.goal).contains(ride.distance),
                  (-Voyage.width...Voyage.width).contains(ride.x),
                  (0...8).contains(ride.altitude) else { return nil }
            tick = UInt16((ride.time * 120).rounded())
            // Even the last millimetre short of the line is unfinished.
            z = ride.arrived ? Self.goal : min(Self.goal-1, UInt16((ride.distance * 32).rounded()))
            x = UInt16(((ride.x + 8) * 1000).rounded())
            y = UInt16((ride.altitude * 1000).rounded())
        }
        func follows(_ prev: Point) -> Bool {
            let ticks = Int(tick) - Int(prev.tick)
            // Allow up to two capture intervals for frames arriving just
            // before a sample is due. Preserve the finish even one tick later.
            // The motion bounds below include max gear, boosts and shortcuts
            // with one quantization unit of tolerance.
            return ((z == Self.goal ? 1 : 12)...24).contains(ticks)
                && z > prev.z && z <= Self.goal && abs(Double(x) / 1000 - 8) <= Voyage.width
                && y <= 8000 && Int(z - prev.z) <= 18*ticks + 1
                && abs(Int(x) - Int(prev.x)) <= 165*ticks + 1
                && abs(Int(y) - Int(prev.y)) <= 90*ticks + 1
        }
    }

    private var level: Level?
    private var points = [Point]()
    var time: Double { points.last?.time ?? 0 }

    init() {}

    mutating func record(_ ride: Voyage) {
        if points.isEmpty {
            level = ride.level
            points.append(.origin)
        }
        guard level == ride.level, let last = points.last, let next = Point(ride),
              next.follows(last) else { return }
        points.append(next)
    }

    private static func key(_ level: Level, _ night: Bool) -> String {
        "tidefall.ghost.v1.\(level.rawValue).\(night ? "night" : "day")"
    }

    static func load(_ level: Level, night: Bool, from store: UserDefaults) -> GhostTrace? {
        guard let data = store.data(forKey:key(level,night)),
              (16...((Int(UInt16.max)/12 + 2)*8)).contains(data.count),
              data.count.isMultiple(of:8) else { return nil }
        let bytes = Array(data)
        func word(_ i: Int) -> UInt16 { UInt16(bytes[i]) | (UInt16(bytes[i+1]) << 8) }
        var trace = GhostTrace()
        trace.level = level
        trace.points.reserveCapacity(bytes.count/8)
        for i in stride(from:0,to:bytes.count,by:8) {
            let p = Point(tick:word(i),z:word(i+2),x:word(i+4),y:word(i+6))
            if let last = trace.points.last {
                guard p.follows(last) else { return nil }
            } else if p != .origin { return nil }
            trace.points.append(p)
        }
        guard trace.points.last?.z == Point.goal else { return nil }
        return trace
    }

    @discardableResult
    func saveIfFaster(_ ride: Voyage, night: Bool, to store: UserDefaults) -> Bool {
        guard ride.finished, ride.arrived, ride.level == level,
              let end = points.last, end.z == Point.goal, Point(ride) == end else { return false }
        if let best = Self.load(ride.level,night:night,from:store), best.time <= time { return false }
        var data = Data(capacity:points.count*8)
        for p in points {
            for value in [p.tick,p.z,p.x,p.y] {
                data.append(UInt8(truncatingIfNeeded:value))
                data.append(UInt8(value >> 8))
            }
        }
        store.set(data,forKey:Self.key(ride.level,night))
        return true
    }

    // The same piecewise-linear track supports both playback by time and
    // split times by distance. Both axes increase strictly, including the finish.
    private func segment(_ value: Double, by axis: KeyPath<Point,Double>) -> (Point,Point,Double)? {
        guard points.count > 1, value >= 0, value <= points[points.count-1][keyPath:axis] + 1e-8 else { return nil }
        var lo = 0, hi = points.count-1
        while hi-lo > 1 {
            let mid = (lo+hi)/2
            if points[mid][keyPath:axis] < value { lo = mid } else { hi = mid }
        }
        let a = points[lo], b = points[hi]
        // Physics integrates fractional seconds, while recorded ticks are exact.
        // Snap a sample within floating-point error of a stored point to it.
        let fraction = b[keyPath:axis] - value < 1e-8 ? 1 :
            (value - a[keyPath:axis]) / (b[keyPath:axis] - a[keyPath:axis])
        return (a,b,min(1,fraction))
    }

    func sample(at time: Double) -> GhostPose? {
        guard let (a,b,t) = segment(time,by:\.time) else { return nil }
        func mix(_ start: UInt16, _ end: UInt16) -> Double {
            Double(start) + (Double(end) - Double(start))*t
        }
        return GhostPose(x:mix(a.x,b.x)/1000 - 8,distance:mix(a.z,b.z)/32,altitude:mix(a.y,b.y)/1000)
    }

    // Positive means the player reached this point before their personal best.
    func lead(at distance: Double, time: Double) -> Double {
        guard time.isFinite, let (a,b,t) = segment(distance,by:\.distance) else { return 0 }
        return a.time + (b.time - a.time)*t - time
    }
}
