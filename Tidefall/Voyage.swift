import Foundation

enum Screen { case harbor, drawing, riding, paused, outfitter, logbook, guide, settings }
enum Signal: Equatable { case spring, leap, settle, amber, current, rock, landfall, purchase }
enum Gear: Int, CaseIterable {
    case sling, board, fin
    var name: String { ["Sling", "Hull", "Fin"][rawValue] }
    var detail: String { ["Launch faster", "Lose less speed", "Carve tighter turns"][rawValue] }
    var symbol: String { ["arrow.up.right", "water.waves", "wind"][rawValue] }
}
struct Journal: Codable, Equatable {
    var bank = 0, best = 0, passages = 0
    // Optional fields keep saves made before the Ice Passage readable.
    var iceBest: Int?
    var lastLevel: Level?
    var rig = [0, 0, 0]
    var music = true, effects = true, haptics = true

    static func load(_ store: UserDefaults) -> Self {
        guard let data = store.data(forKey: "tidefall.v1"),
              let book = try? JSONDecoder().decode(Journal.self, from: data),
              (0...99999999).contains(book.bank), (0...Int(Voyage.goal)).contains(book.best),
              (0...Int(Voyage.goal)).contains(book.iceBest ?? 0),
              (0...99999999).contains(book.passages), book.rig.count == Gear.allCases.count,
              book.rig.allSatisfy({ (0...4).contains($0) }) else { return Self() }
        return book
    }
    func save(_ store: UserDefaults) {
        store.set(try? JSONEncoder().encode(self), forKey: "tidefall.v1")
    }
    func cost(_ item: Gear) -> Int? {
        let n = rig[item.rawValue]
        return n < 4 ? [12, 30, 55, 85][n] : nil
    }
    mutating func buy(_ item: Gear) -> Bool {
        guard let price = cost(item), bank >= price else { return false }
        bank -= price
        rig[item.rawValue] += 1
        return true
    }
}

enum Level: Int, CaseIterable, Codable {
    case coast = 1, ice = 2

    var title: String { self == .coast ? "The Lost Coast" : "The Ice Passage" }
    var shores: [String] {
        self == .coast ? Voyage.shores : ["Mammoth Fjord", "Crystal Vault", "Aurora Sound"]
    }
}

struct Mark {
    enum Kind { case amber, current, reef, headland, shelf }
    let kind: Kind
    let x, z: Double
    let size: Double
    init(_ kind: Kind, _ x: Double, _ z: Double, _ size: Double = 1) {
        self.kind = kind
        self.x = x
        self.z = z
        self.size = size
    }
}

struct Voyage {
    static let goal = 1500.0
    static let shores = ["Fern Strait", "Thunder Arch", "Ember Reach"]
    static let width = 7.5
    static let course: [Mark] = {
        // Curving strings of amber lead into a current. Each reef leaves a navigable line.
        var list: [Mark] = []
        let lanes = [0, -4, 3, 5, -2, -5, 1, 5, 0, -4, 2, 5, -3, 0, 4, -4, -1, 5, 2, -5, 0, 4, -3, 3, 0]
        for i in lanes.indices {
            let z = Double(i * 60)
            let lane = Double(lanes[i])
            let from = Double(lanes[max(0, i-1)])
            for k in 1...3 {
                list.append(Mark(.amber, from + (lane-from)*Double(k)/3, z + 8 + 10*Double(k)))
            }
            list.append(Mark(.current, lane, z + 50))
            let side = i % 2 == 0 ? 1.0 : -1.0
            if i > 0 {
                let blocked = lane == 0 ? side*4 : (abs(lane) >= 3 ? 0 : (lane < 0 ? 4.0 : -4.0))
                list.append(Mark(.reef, blocked, z + 46, 1.2 + Double(i%3)*0.17))
                let outer = lane >= 0 ? -6.2 : 6.2
                if i > 6 && i%3 != 0 && abs(outer-blocked) > 4.0 {
                    list.append(Mark(.reef, outer, z + 50, 1.6))
                }
            }
            list.append(Mark(.headland, side * (15 + Double(i%4)), z + 21, 3.0 + Double(i%5)))
            list.append(Mark(.headland, -side * 17, z + 54, 4.5))
        }
        return list.sorted { $0.z < $1.z }
    }()

    static let shelfBonus = 5
    private static let iceCourse: [Mark] = {
        // The repeated lanes at 4, 12 and 20 give each shelf a straight approach
        // and a full 30 metres to land before the next current.
        let lanes: [Double] = [0, 4, 1, -4, -4, 2, 5, -2, -5, 1, 5, 0, 0,
                               -5, -2, 5, 2, -5, 0, 4, 4, -2, -5, 1, 0]
        var list: [Mark] = []
        for (i,lane) in lanes.enumerated() {
            let z = Double(i * 60)
            let from = lanes[max(0,i-1)]
            let shelf = i == 4 || i == 12 || i == 20
            list.append(Mark(.current, lane, z+50))
            if shelf {
                list.append(Mark(.shelf, 0, z+20, Voyage.width))
                list.append(Mark(.amber, lane, z+6))
                list.append(Mark(.amber, lane, z+35))
            } else {
                for k in 1...3 {
                    let u = Double(k)/3
                    list.append(Mark(.amber, from+(lane-from)*u, z+4+34*u))
                }
                // Alternating floes frame the safe line and tighten toward the finish.
                let gap = 4.95 - Double(i)*0.025
                for side in [-1.0,1.0] {
                    let x = lane + side*gap
                    if abs(x) <= Voyage.width {
                        list.append(Mark(.reef, x, z+47+side*2, 1.35+Double(i%3)*0.12))
                    }
                }
            }
            let side = i.isMultiple(of:2) ? 1.0 : -1.0
            list.append(Mark(.headland, side*16, z+9, 3.2+Double(i%4)))
            list.append(Mark(.headland, -side*19, z+42, 5))
        }
        return list.sorted { $0.z < $1.z }
    }()

    var level: Level = .coast
    var marks: [Mark] { level == .ice ? Self.iceCourse : Self.course }
    var distance = 0.0, speed = 0.0, x = 0.0, target = 0.0, lateral = 0.0
    var altitude = 0.0, vertical = 0.0, time = 0.0
    var clearance = 0.0
    var impact = 0.0, boost = 0.0, splash = 0.0, glint = 0.0
    var earned = 0, chain = 0, longest = 0, reefs = 0, passed = 0
    var shelvesCleared = 0
    var clearedShelf = false
    var finished = false
    var zone: Int { min(2, Int(distance/500)) }
    var shore: String { level.shores[zone] }
    var nextShore: String { zone + 1 < level.shores.count ? level.shores[zone+1] : "Finish" }
    var metresToNext: Int { Int(ceil(Double(zone+1)*500 - distance)) }
    var jumpWindow: Bool { jumpTarget != nil }
    var shelfAhead: Bool { jumpTarget == .shelf }
    // Give the rider time to line up before the shorter, speed-dependent jump cue.
    var shelfWarning: Int? {
        guard level == .ice, !finished, altitude == 0, vertical == 0, speed > 4.6 else { return nil }
        for mark in marks[passed...] {
            let ahead = mark.z - distance
            if ahead > min(60, 2.1 * speed) { break }
            if mark.kind == .shelf && ahead > 0.78 * (speed - 1.4) { return Int(ceil(ahead)) }
        }
        return nil
    }
    // At 6.8 m/s vertical speed the board clears a reef after about 0.17 s
    // and drops below it again at 0.89 s. Leave a margin for deceleration.
    private var jumpTarget: Mark.Kind? {
        guard !finished, altitude == 0, vertical == 0, speed > 4.6 else { return nil }
        for mark in marks[passed...] {
            let ahead = mark.z - distance
            if ahead > 0.78*(speed - 1.4) { break }
            if (mark.kind == .reef || mark.kind == .shelf) && ahead >= 0.2*speed &&
                abs(x-mark.x) < mark.size+0.36 { return mark.kind }
        }
        return nil
    }
    var arrived: Bool { distance >= Self.goal }
    var haul: Int { earned + Int(distance / 45) + (arrived ? 25 : 0) }
    var speedKPH: Int { Int((speed * 3.6).rounded()) }
    static func tension(_ seconds: Double) -> Double {
        let t = seconds.truncatingRemainder(dividingBy: 2.4)
        return min(1, min(t, 2.4-t)/1.05)
    }
    mutating func launch(_ power: Double, gear: Journal) {
        self = Voyage(level: level)
        speed = 16 + min(1, max(0, power))*13 + Double(gear.rig[0])*2
        vertical = 3.1 + power*2.2
        boost = 0.36
    }
    mutating func steer(_ position: Double) {
        target = min(Self.width, max(-Self.width, position))
    }
    mutating func jump() -> Bool {
        guard !finished, altitude == 0, vertical == 0, speed > 4 else { return false }
        vertical = 6.8
        speed -= 0.65
        return true
    }
    mutating func step(_ dt: Double, gear: Journal) -> [Signal] {
        guard !finished, dt > 0 else { return [] }
        var cues = [Signal]()
        time += dt
        impact = max(0, impact-dt)
        clearance = max(0,clearance-dt)
        if clearance == 0 { clearedShelf = false }
        boost = max(0, boost-dt)
        splash = max(0, splash-dt)
        glint = max(0, glint-dt)
        let fin = Double(gear.rig[2])
        let maxRate = 12 + 1.7*fin
        let desired = min(maxRate, max(-maxRate, (target-x)*(6+fin)))
        lateral += (desired-lateral)*(1-exp(-dt*(10+fin)))
        x = min(Self.width, max(-Self.width, x+lateral*dt))
        if altitude > 0 || vertical > 0 {
            vertical -= 12.8*dt
            altitude += dt*vertical
            if altitude <= 0 {
                altitude = 0
                vertical = 0
                splash = 0.45
                cues.append(.settle)
            }
        }
        // Resistive drag, a small cost for pushing water aside, and reduced drag in flight.
        let drag = (0.66 + speed*speed*0.00135) * (1 - Double(gear.rig[1])*0.075)
        let loss = altitude > 0 ? drag*0.58 : drag + abs(lateral)*0.028
        speed = max(0, speed - dt*loss)
        distance = min(Self.goal, distance + speed*dt)
        let route = marks
        while passed < route.count, route[passed].z <= distance {
            let m = route[passed]
            passed += 1
            let error = abs(x-m.x)
            switch m.kind {
            case .amber where error < 1.65:
                earned += 1
                glint = 0.28
                cues.append(.amber)
            case .current:
                if error < 2.25 && altitude < 0.85 {
                    chain += 1
                    longest = max(chain, longest)
                    boost = 0.8
                    speed = min(38, speed + 3.5 + min(1.8, Double(chain)*0.35))
                    earned += min(chain, 4)
                    cues.append(.current)
                } else { chain = 0 }
            case .reef, .shelf:
                guard error < m.size+0.36 else { break }
                if altitude >= 0.94 {
                    clearance = 1.05
                    clearedShelf = m.kind == .shelf
                    if clearedShelf {
                        shelvesCleared += 1
                        earned += Self.shelfBonus
                        glint = 0.28
                        cues.append(.amber)
                    }
                    break
                }
                impact = 0.65
                chain = 0
                reefs += 1
                speed = max(0, speed*0.74-1.6)
                cues.append(.rock)
            default: break
            }
        }
        if speed < 3.5 || arrived {
            finished = true
            speed = 0
            cues.append(.landfall)
        }
        return cues
    }
}
