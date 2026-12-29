import Foundation

enum Legend: Int, CaseIterable {
    case classic, surge, kestrel, lantern, eclipse
    var name: String { ["Classic","Surge","Kestrel","Lantern","Eclipse"][rawValue] }
    var symbol: String { ["water.waves","bolt.fill","wind","diamond.fill","moon.stars.fill"][rawValue] }
    var price: Int { [0,350,550,750,0][rawValue] }
    var requirement: String { self == .eclipse ? "12 stamps" : "" }
    var detail: String {
        switch self {
        case .classic: return "Your original board with all your gear."
        case .surge: return "Every close pass gives a boost and double amber."
        case .kestrel: return "Land a trick for double amber and a speed boost."
        case .lantern: return "Spot caves earlier. Wider entry and double treasure."
        case .eclipse: return "All three board powers on night rides."
        }
    }
}

enum Mission: Int, CaseIterable {
    case finish, aerial, treasure
    var name: String { ["Landfall","Air show","Hidden depths"][rawValue] }
    var symbol: String { ["flag.checkered","figure.surfing","diamond.fill"][rawValue] }
    var detail: String { ["Finish the 1,500 m crossing.", "Land three tricks in one ride.", "Recover any of the three crystals."][rawValue] }
    var bonus: Int { [40,60,80][rawValue] }
    func met(_ ride: Voyage) -> Bool {
        switch self {
        case .finish: return ride.arrived
        case .aerial: return ride.trickCount >= 3
        case .treasure: return ride.treasure
        }
    }
    func bit(_ level: Level) -> UInt32 { 1 << ((level.rawValue-1)*3 + rawValue) }
}

struct CollectionLog: Codable, Equatable {
    var stamps: UInt32 = 0
    var boards: Set<Int> = []
    var equipped = Legend.classic.rawValue
    var moonlight = false
    var ghost = true
}

extension Journal {
    var collection: CollectionLog {
        get { extras ?? CollectionLog() }
        set { extras = newValue }
    }
    var stampCount: Int { (collection.stamps & 0x3fff_ffff).nonzeroBitCount }
    func completed(_ task: Mission, on level: Level) -> Bool {
        collection.stamps & task.bit(level) != 0
    }
    // A distance record predates stamps on older installs. Honour those
    // finishes without paying the completion award a second time.
    mutating func importFinishes() {
        for level in Level.allCases where best(for:level) == Int(Voyage.goal) {
            collection.stamps |= Mission.finish.bit(level)
        }
    }
    mutating func award(_ ride: Voyage) -> [Mission] {
        let new = Mission.allCases.filter { $0.met(ride) && !completed($0,on:ride.level) }
        for task in new { collection.stamps |= task.bit(ride.level) }
        return new
    }
    var legend: Legend {
        guard let board = Legend(rawValue:collection.equipped), owns(board) else { return .classic }
        return board
    }
    func eligible(_ board: Legend) -> Bool { board != .eclipse || stampCount >= 12 }
    func owns(_ board: Legend) -> Bool {
        if board == .eclipse { return eligible(board) }
        return board == .classic || collection.boards.contains(board.rawValue)
    }
    mutating func equip(_ board: Legend) -> Bool {
        guard eligible(board) else { return false }
        if !owns(board) {
            guard bank >= board.price else { return false }
            bank -= board.price
            collection.boards.insert(board.rawValue)
        }
        collection.equipped = board.rawValue
        return true
    }
}

enum Trick: Int, CaseIterable {
    case spin, flip, grab
    var name: String { ["Spin","Flip","Grab"][rawValue] }
    var key: String { ["J","K","L"][rawValue] }
    var bonus: Int { [6,10,8][rawValue] }
}

struct Passage {
    // Odd turns have a single jump slot 13 m before the arch. Each tunnel
    // ends before the following wildlife crossing, pursuit or finish line.
    private static let turns = [3,11,23]
    static var count: Int { turns.count }
    let index: Int
    let mouth, crystal: Double
    var turn: Int { Self.turns[index] }
    var entry: Double { Double(turn * 60 + 30) }
    var gem: Double { entry + 68 }
    var exit: Double { entry + 84 }
    var name: String { ["Jade Grotto","Blue Vault","Ember Arch"][index] }
    var tint: (Double,Double,Double) { [(0.21,1,0.55),(0.07,0.85,1),(1,0.49,0.16)][index] }

    init(_ level: Level, index: Int) {
        self.index = index
        let lanes = level.world.lanes, turn = Self.turns[index]
        mouth = lanes[turn] >= 0 ? -5.3 : 5.3
        crystal = lanes[turn+1]
    }
    private static let routes = Level.allCases.map { level in
        turns.indices.map { Passage(level,index:$0) }
    }
    static func current(_ level: Level, at distance: Double) -> Passage {
        let path = routes[level.rawValue-1]
        return path.first { distance < $0.exit } ?? path[path.count-1]
    }
    func center(at z: Double) -> Double {
        let t = max(0,min(1,(z-entry)/(gem-entry)))
        return mouth + (crystal-mouth)*t
    }
}

extension Voyage {
    var event: Peril { peril.event }
    var eventIntensity: Double { peril.intensity }
    var passage: Passage { Passage.current(level,at:distance) }
    var enteredCave: Bool { enteredCaves.contains(passage.index) }
    var treasure: Bool { !crystals.isEmpty }
    var underground: Bool {
        let cave = passage
        return enteredCaves.contains(cave.index) && distance >= cave.entry && distance < cave.exit
    }
    var caveRadius: Double { powered(.lantern) ? 2.6 : 1.8 }
    var caveVisible: Bool {
        let ahead = passage.entry - distance
        return !finished && ahead > 0 && ahead <= (powered(.lantern) ? 92 : 50)
    }
    // Steering toward the arch may cross a reef even when the rider is
    // currently lined up with a gap. Give the whole turn a takeoff cue.
    var caveJump: Bool {
        guard caveVisible, altitude == 0, vertical == 0, speed > 4.6 else { return false }
        let ahead = Self.jumpCenter(passage.turn) - distance
        return ahead <= 0.68*(speed-1) && ahead >= 0.2*forwardSpeed
    }
    var treasureValue: Int { powered(.lantern) ? 120 : 60 }
    func powered(_ item: Legend) -> Bool { board == item || (board == .eclipse && night) }

    var canTrick: Bool { jumping && trick == nil && !finished && vertical >= -0.65 }
    var trickProgress: Double {
        guard trick != nil else { return 0 }
        return max(0,min(1,(trickStart-vertical)/(trickStart+6.6)))
    }
    mutating func perform(_ move: Trick) -> Bool {
        guard canTrick else { return false }
        trick = move
        trickStart = vertical
        return true
    }

    private mutating func reward(_ title: String, _ amount: Int, boostSpeed: Bool = false) {
        earned += amount
        toast = title + "  +" + String(amount)
        toastTime = 1.35
        glint = 0.22
        if boostSpeed {
            // Restore speed without exceeding the full-speed jump envelope.
            speed = min(38,speed + 5)
            burstTime = 1.05
            boost = 1
        }
    }
    mutating func landTrick(_ cues: inout [Signal]) {
        guard let move = trick else { return }
        trick = nil
        trickCount += 1
        let extra = powered(.kestrel)
        reward(move.name,move.bonus * (extra ? 2 : 1),boostSpeed:extra)
        cues.append(.perfect)
    }

    mutating func skim(_ wave: Wake, cues: inout [Signal]) {
        let gap = (wave.tail-x)*wave.direction - Wake.boardRadius
        guard altitude < 0.45, gap >= 0, gap < 1 else { return }
        nearMisses += 1
        let surge = powered(.surge)
        let release = surge || charged
        charged = !release
        reward(release ? "Close pass · Boost" : "Close pass · ½ charge",surge ? 24 : 12,boostSpeed:release)
        cues.append(.shortcut)
    }

    mutating func explore(from previous: Double, dt: Double, cues: inout [Signal]) -> Bool {
        let cave = passage
        if previous < cave.entry && distance >= cave.entry && abs(x-cave.mouth) <= caveRadius {
            enteredCaves.insert(cave.index)
            cues.append(.breach)
        }
        if previous < cave.gem && distance >= cave.gem && enteredCaves.contains(cave.index) &&
            abs(x-cave.crystal) <= caveRadius && crystals.insert(cave.index).inserted {
            reward("Crystal \(crystals.count)/\(Passage.count)",treasureValue)
            cues.append(.purchase)
        }
        let prior = event, escaped = peril.escapes
        let caught = peril.update(level:level,distance:distance,speed:forwardSpeed,dt:dt)
        if prior == .none && event != .none { cues.append(.breach) }
        if peril.escapes > escaped {
            reward("Escaped",15)
            cues.append(.shortcut)
        }
        return caught
    }
}
