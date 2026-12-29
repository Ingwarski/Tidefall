import Foundation

enum Peril: Int {
    case none = 0, shark, tsunami, glacier, eruption

    var name: String {
        switch self {
        case .none: return ""
        case .shark: return "Shark chase"
        case .tsunami: return "Tsunami"
        case .glacier: return "Glacier collapse"
        case .eruption: return "Eruption"
        }
    }

    var hint: String {
        self == .none ? "" : "Catch currents to escape"
    }

    var crashText: String {
        switch self {
        case .none: return ""
        case .shark: return "Caught by the shark"
        case .tsunami: return "Swept away by the wave"
        case .glacier: return "Caught in the ice"
        case .eruption: return "Overtaken by lava"
        }
    }

    static func disaster(on level: Level) -> Peril {
        switch level {
        case .ice, .frost: return .glacier
        case .caldera, .comet: return .eruption
        default: return .tsunami
        }
    }
}

struct PerilRun {
    // Both sections contain three currents and leave the animal crossings
    // and hidden passage free. Their upper bounds are the escape lines.
    private static let chase = 435.0..<605.0
    private static let disaster = 1100.0..<1260.0

    private(set) var event: Peril = .none
    private(set) var intensity = 0.0
    private(set) var danger = 0.0
    private(set) var escapes = 0

    mutating func update(level: Level, distance: Double, speed: Double, dt: Double) -> Bool {
        guard danger < 1 else { return true }
        guard dt > 0 else { return false }

        let chase = Self.chase
        let disaster = Self.disaster
        if event != .none && distance >= (event == .shark ? chase.upperBound : disaster.upperBound) {
            escapes += 1
            event = .none
            intensity = 0
            danger = 0
        }
        let section: Range<Double>
        if chase.contains(distance) {
            section = chase
        } else if disaster.contains(distance) {
            section = disaster
        } else {
            return false
        }

        if event == .none {
            event = section == chase ? .shark : Peril.disaster(on:level)
            danger = 0.20
        }
        // A 64 m scale gives the board a 51.2 m head start. At a 10 m/s
        // deficit the rider has just over five seconds to find a current.
        // Extra speed can restore the lead, but cannot stockpile protection.
        let pursuitSpeed = 24 + 0.5*Double(level.rawValue-1) + (event == .shark ? 0 : 1.5)
        danger = min(1,max(0,danger + (pursuitSpeed-speed)*dt/64))
        let ramp = min(1,(distance-section.lowerBound)/32,(section.upperBound-distance)/22)
        intensity = ramp*ramp*(3-2*ramp)
        return danger >= 1
    }
}

// A breaking wave, a slab of ice or a volcanic bomb can hit the board even
// at the apex of a jump. Water, audio, the warning and physics share one plan.
struct DisasterStrike: Equatable {
    static let warning = 56.0
    static let splash = 6.0
    static let draft = 0.53
    let kind: Peril
    let x, z, radius, channel, approachSide: Double
    var bodyRadius: Double { radius-0.36 } // The board extends past its centre.

    func hits(_ line: Double) -> Bool { abs(line-x) < radius }
    var crash: Crash { kind == .glacier ? .icefall : kind == .eruption ? .lava : .breaker }
    var warningSound: Signal { kind == .glacier ? .fracture : kind == .eruption ? .blast : .surge }
    var impactSound: Signal { kind == .eruption ? .steam : .plunge }
    var name: String { kind == .glacier ? "Icefall" : kind == .eruption ? "Lava bomb" : "Tsunami" }
    var symbol: String { kind == .glacier ? "snowflake" : kind == .eruption ? "flame.fill" : "water.waves" }

    // Place the strike between the last coin and its current. Keep a buffer
    // on the current line for keyboard sampling and turns out of the gold fork.
    private static func placements(_ level: Level, turn: Int, z: Double) -> [Self] {
        let kind = Peril.disaster(on:level)
        let radius = kind == .tsunami ? 2.82 : 2.65
        let channel = level.world.lanes[turn]
        let side = channel < 0 ? 1.0 : -1.0
        // On a long diagonal the last pickup can still be several metres
        // from the current. Give an early strike extra room for that carve.
        let lead = Double(turn*60+50)-z
        let buffer = 1.45 + (abs(channel) >= 2 ? max(0,lead-4)*0.15 : 0)
        let near = channel + side*(radius+buffer)
        let far = side*4.55
        let positions = channel == 0 ? [-4.55,-4.3,4.3,4.55] :
            (0...4).map { near+(far-near)*Double($0)/4 }
        return positions.enumerated().map { index,x in
            // Either cliff can release ice, even on long straight sections.
            let approach = index < positions.count/2 ? side : -side
            return Self(kind:kind,x:x,z:z,radius:radius,channel:channel,approachSide:approach)
        }
    }

    // Build combinations once, outside the 120 Hz step. Warnings must never
    // overlap, including when two consecutive impacts have different offsets.
    private static let routes: [[[Self]]] = Level.allCases.map { level in
        var options = [[Self]]()
        for first in [1188.0,1177,1181,1185] {
            for second in [1248.0,1237,1241,1245] where second-first > warning {
                for a in placements(level,turn:19,z:first) {
                    for b in placements(level,turn:20,z:second) { options.append([a,b]) }
                }
            }
        }
        return options
    }

    static func layouts(_ level: Level) -> [[Self]] { routes[level.rawValue-1] }

    static func draw(_ level: Level, after last: Int?) -> Int {
        let options = layouts(level)
        guard let last, options.indices.contains(last) else { return options.indices.randomElement()! }
        let previous = options[last]
        let candidates = options.indices.filter { index in
            zip(options[index],previous).allSatisfy { next,old in
                abs(next.z-old.z) >= 3 && abs(next.x-old.x) >= 0.55
            }
        }
        return candidates.randomElement()!
    }
}

extension Voyage {
    var strikes: [DisasterStrike] { DisasterStrike.layouts(level)[pattern] }

    var strikeWarning: DisasterStrike? {
        guard !finished else { return nil }
        return strikes.first { $0.z > distance && $0.z-distance <= DisasterStrike.warning }
    }

    // Interpolate to the crossing plane. The end of a fast carve can be
    // outside the hazard even though the board hit it mid-step.
    func strikeContact(from z: Double, line: Double, cues: inout [Signal]) -> (x:Double,strike:DisasterStrike)? {
        guard distance >= 1100 && z < 1260 else { return nil }
        for block in strikes {
            let warning = block.z-DisasterStrike.warning
            let impact = block.z-DisasterStrike.splash
            if z < warning && distance >= warning { cues.append(block.warningSound) }
            if z < impact && distance >= impact { cues.append(block.impactSound) }
            guard z < block.z && distance >= block.z else { continue }
            let contact = line + (x-line)*(block.z-z)/(distance-z)
            if block.hits(contact) { return (contact,block) }
        }
        return nil
    }
}
