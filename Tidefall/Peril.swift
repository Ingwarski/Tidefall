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

// The lip of a fallen block is a crossing plane, just like a reef. Its
// vertical face extends above the highest jump, including fully ranked springs.
struct Icefall {
    static let warning = 56.0
    static let splash = 6.0
    static let draft = 0.53
    var iceRadius: Double { radius-0.36 }
    let x, z, radius: Double  // Effective radius includes the board's 0.36 m.
    let channel: Double

    func hits(_ line: Double) -> Bool { abs(line-x) < radius }

    private static let passage = [
        Icefall(x:-0.4,z:1188,radius:2.7,channel:4),
        Icefall(x:0.4,z:1248,radius:2.4,channel:4)
    ]
    private static let frost = [
        Icefall(x:0.3,z:1188,radius:2.8,channel:-4),
        Icefall(x:-1.8,z:1248,radius:2.5,channel:2)
    ]
    static func route(_ level: Level) -> [Icefall] {
        switch level {
        case .ice: return passage
        case .frost: return frost
        default: return []
        }
    }
}

extension Voyage {
    var icefalls: [Icefall] { Icefall.route(level) }

    var iceWarning: Icefall? {
        guard !finished else { return nil }
        return icefalls.first { $0.z > distance && $0.z-distance <= Icefall.warning }
    }

    // Track the actual crossing inside this 120 Hz step. A fast carve near
    // the lip must not be judged from a position already beyond the block.
    func iceContact(from z: Double, line: Double, cues: inout [Signal]) -> (x:Double,z:Double)? {
        for block in icefalls {
            if z < block.z-Icefall.warning && distance >= block.z-Icefall.warning { cues.append(.fracture) }
            if z < block.z-Icefall.splash && distance >= block.z-Icefall.splash { cues.append(.plunge) }
            guard z < block.z && distance >= block.z else { continue }
            let contact = line + (x-line)*(block.z-z)/(distance-z)
            if block.hits(contact) { return (contact,block.z) }
        }
        return nil
    }
}
