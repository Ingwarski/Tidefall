import Foundation

enum Level: Int, CaseIterable, Codable {
    case coast = 1, ice, mangrove, canyon, ruins, tempest, geode, caldera, frost, comet

    var next: Level? { Level(rawValue:rawValue + 1) }
    var title: String { world.title }
    var symbol: String { world.symbol }
    var shores: [String] { world.shores }
    var isPolar: Bool { self == .ice || self == .frost }
    var barrierName: String { world.barrier }
    var barrierCount: Int { world.barriers.count }
    var world: World { World.all[rawValue-1] }
    var difficulty: Double { Double(max(0, rawValue-2)) }
    var currentRadius: Double { 2.25 - difficulty*0.095 }
    var waterDrag: Double { 1 + difficulty*0.044 }
}

// One source of truth for every current, branch, wave and jump on a crossing.
// Each shoreline is 500 m long. Indices identify the 60 m turns on the course.
struct World {
    let title, symbol, art, barrier: String
    let shores: [String]
    let lanes: [Double]
    let barriers: Set<Int>
    let gold: [Double]
    init(_ title: String, _ symbol: String, _ art: String, _ barrier: String, _ shores: [String],
         _ lanes: [Double], _ turns: [Int], _ gold: [Double]) {
        self.title = title
        self.symbol = symbol
        self.art = art
        self.barrier = barrier
        self.shores = shores
        self.lanes = lanes
        self.barriers = Set(turns)
        self.gold = gold
    }
    static let all: [World] = [
        World("The Lost Coast","water.waves","dawn","Reef", Voyage.shores, Level.coastLanes, [], [-4.75,5.35,-5.4]),
        World("The Ice Passage","snowflake","fjord","Ice shelf",
              ["Mammoth Fjord","Crystal Vault","Aurora Sound"], Level.iceLanes,[4,12,20],[6,-3.4,-5.2]),
        World("The Mangrove Run","leaf.fill","mangrove","Fallen tree",
              ["Root Channel","Emerald Falls","Firefly Lagoon"],
              [0,-3,3,1,-4,-1,4,2,-3,-1,4,0,-5,-1,3,1,-4,0,5,1,-3,2,4,-1,0],
              [4,8,14,20],[-3.5,-3,-2.5]),
        World("Amber Canyon","mountain.2.fill","canyon","Sandstone ledge",
              ["Red Narrows","Sky Bridge","Sunset Spires"],
              [0,3,-3,-1,4,0,-4,1,5,0,-5,0,4,-1,-5,0,4,1,-5,-1,4,0,-5,1,0],
              [4,6,12,16,22],[4,3.5,3]),
        World("The Drowned City","building.columns.fill","ruins","Sunken wall",
              ["Sentinel Bay","The Aqueduct","Moonlit Temple"],
              [0,-4,2,5,0,-5,1,4,-2,-5,2,5,-1,-4,2,5,0,-4,3,0,-5,1,5,0,-3],
              [4,8,12,14,20,24],[-4,-4.5,-4]),
        World("Stormbreak","cloud.bolt.rain.fill","tempest","Breaker",
              ["Basalt Point","Thunder Strait","The Eye"],
              [0,4,-2,-5,1,5,-1,-5,1,5,-2,-5,1,5,-1,-5,2,5,-2,-5,1,5,-2,-5,0],
              [4,6,8,12,16,20,22],[4.5,5,4.5]),
        World("The Crystal Deep","diamond.fill","geode","Crystal seam",
              ["Quartz Gate","Amethyst Hall","Glowworm Lake"],
              [0,-4,3,-3,4,-2,5,-1,-5,2,-4,3,-3,4,-2,5,-2,4,-3,3,-4,2,-5,1,5],
              [4,6,8,12,14,16,20,24],[-4,3.5,4]),
        World("The Ash Coast","flame.fill","caldera","Lava ridge",
              ["Cinder Bay","Lava Falls","The Caldera"],
              [0,4,-3,3,-4,3,-4,1,-5,2,-4,3,-4,2,-5,2,-4,3,-4,3,-3,4,-2,5,-2],
              [4,6,8,12,14,16,20,22,24],[4,3,4]),
        World("Frostfall","wind.snow","frost","Ice shelf",
              ["Needle Sound","Whiteout Pass","Polar Eclipse"],
              [0,-4,3,-4,3,-4,3,-3,5,-2,4,-3,5,-2,5,-3,4,-4,3,-4,2,-5,2,-5,3],
              [4,6,8,9,12,14,16,20,22,24],[-4.75,-4.75,-5.25]),
        World("The Last Tide","sparkles","comet","Meteor ridge",
              ["Comet Strait","Impact Basin","Dawn Gate"],
              [0,4,-4,3,-5,3,-5,3,-4,4,-4,4,-3,5,-3,5,-3,4,-4,4,-4,3,-5,3,-5],
              [4,6,8,9,12,14,16,17,20,22,24],[4.75,4.75,4.75])
    ]
}

// Build one immutable layout at launch. Rendering, the hints and every
// collision test read the same world coordinates for the entire ride.
struct CourseLayout {
    static let variants = 0..<8
    let level: Level
    let variant: Int
    let forks: [Fork]
    let wakes: [Wake]
    let barriers: Set<Int>

    static func draw(after last: Int?) -> Int {
        guard let last, variants.contains(last) else { return variants.randomElement()! }
        // Change the species at every encounter as well as the crossing plane.
        return variants.filter { $0 % 3 != last % 3 }.randomElement()!
    }

    // Odd multipliers permute all eight timings, giving each bend a
    // different rhythm without repeating a position between variants.
    static func phase(_ variant: Int, turn: Int) -> Int {
        variant * (2*turn + 1) % variants.count
    }

    init(_ level: Level, variant: Int) {
        self.level = level
        self.variant = variant
        let turns = level == .coast ? [2,8,18] : [2,10,18]
        forks = zip(turns,level.world.gold).map { turn, gold in
            // The shortcut saves six metres. Keep its full landing distance
            // and move the gate and rock across the water together.
            let offset = Double(Self.phase(variant,turn:turn)) * 0.125
            return Fork(level.world.lanes,turn:turn,gold:gold + (gold < 0 ? -offset : offset))
        }
        let middle = level == .ruins ? 15 : 13
        wakes = [5,middle,21].map { Wake(level,turn:$0,variant:variant) }

        // Move walls between compatible turns within the same stretch.
        // Preserve difficulty, trail count, fork turns and cave entrances.
        var walls = level.world.barriers
        for group in [[4,6,8], [12,14,16], [20,22,24], [7,9], [15,17]] {
            let shift = Self.phase(variant,turn:group[0]) % group.count
            walls.subtract(group)
            for (i,turn) in group.enumerated() where level.world.barriers.contains(turn) {
                walls.insert(group[(i + shift) % group.count])
            }
        }
        barriers = walls
    }

    // Vary the two banks independently while keeping the approach clear.
    func reefOffset(turn: Int, side: Double) -> Double {
        let bend = side > 0 ? turn : turn+1
        return 0.25 * Double(Self.phase(variant,turn:bend))
    }

    func jumpCenter(_ turn: Int) -> Double {
        if turn == 1 { return 72 } // The opening trail teaches the jump.
        let phase = Double(Self.phase(variant,turn:turn))
        // Even turns move earlier, odd ones later. Keep at least 56 m
        // between jumps, and 62 m out of a boosted gold channel. Binary
        // fractions keep all five coins on exactly the same trail center.
        let lead = turn.isMultiple(of:2) ? 20 - phase*0.5 : 17 + phase*0.25
        return Double(turn*60) + lead
    }
}

extension Voyage {
    static func reefGate(_ route: inout [Mark], layout: CourseLayout, turn: Int, from: Double, lane: Double,
                         gap: Double, radius: Double) {
        let z = layout.jumpCenter(turn)
        let start = Double(turn*60-10)
        let t = (z-start)/60
        let line = turn == 1 ? 0 : from + (lane-from)*t
        let gold = layout.forks.first { $0.exit == start }?.goldX ?? from
        let returnLine = gold + (lane-gold)*t
        let cave = Passage.current(layout.level,at:z)
        let caveLine = z >= cave.entry && z < cave.exit ? cave.center(at:z) : line
        for side in [-1.0,1.0] {
            // Leave room for the slalom, the coin trail and the crossing
            // back from the gold channel on the opposite bank.
            let margin = turn == 1 ? 2.45 : 1.1
            let edge = max(side*line,side*returnLine,side*caveLine)
            let bank = max(side*lane + gap,edge + radius + margin)
            if bank <= width+0.6 {
                let drift = layout.reefOffset(turn:turn,side:side)
                // The tutorial's fixed-depth reefs must move laterally even
                // when the outer bank is already at the edge of the screen.
                let shift = turn == 1 && bank > width-1.2 ? -drift/2 : drift
                route.append(Mark(.reef,side*min(width+0.6,bank+shift),z,radius))
            }
        }
    }

    static func expedition(_ layout: CourseLayout) -> [Mark] {
        let level = layout.level
        let world = level.world
        var route = [Mark]()
        for (i,lane) in world.lanes.enumerated() {
            let z = Double(i*60)
            let from = world.lanes[max(0,i-1)]
            let crossing = layout.barriers.contains(i)
            let middle = layout.jumpCenter(i)
            if crossing || !i.isMultiple(of:2) {
                let slope = i == 1 ? 0 : (lane-from)/60
                trail(&route,center:middle,x:from + (middle-z+10)*slope,slope:slope)
            }
            route.append(Mark(.current,lane,z+50))
            if level == .ice && crossing {
                route.append(Mark(.amber,from,z+6))
                route.append(Mark(.amber,lane,z+35))
            } else {
                for k in 1...3 where !crossing || k == 3 {
                    let t = Double(k)/3
                    let depth = level == .ice ? z+4+34*t : z+8+10*Double(k)
                    route.append(Mark(.amber,from+(lane-from)*t,depth))
                }
            }
            if crossing {
                route.append(Mark(.shelf,0,middle,Self.width))
            } else if let fork = layout.forks.first(where: { $0.exit == z+50 }) {
                if level == .coast && i == 2 {
                    route.append(Mark(.reef,-Double(layout.variant)*0.125,fork.rockZ,1.37))
                }
                route.append(Mark(.reef,fork.goldX,fork.rockZ,Fork.radius-0.36))
            } else if level == .coast {
                if i > 2 { coastReefs(&route,layout:layout,turn:i,middle:middle,from:from,lane:lane) }
            } else if level == .ruins && i == 13 {
                // The Aqueduct has a single pillar to the right of its coins.
                route.append(Mark(.reef,0,middle,1.31+0.04*level.difficulty))
            } else if i > 0 {
                let gap = level == .ice ? 4.95-Double(i)*0.025 : 5.35-0.19*level.difficulty
                let radius = level == .ice ? 1.35+Double(i%3)*0.12 : 1.31+0.04*level.difficulty
                reefGate(&route,layout:layout,turn:i,from:from,lane:lane,gap:gap,radius:radius)
            }
            let side = i.isMultiple(of:2) ? 1.0 : -1
            switch level {
            case .coast:
                route.append(Mark(.headland,side*(15+Double(i%4)),z+21,3.0+Double(i%5)))
                route.append(Mark(.headland,-side*17,z+54,4.5))
            case .ice:
                route.append(Mark(.headland,side*16,z+9,3.2+Double(i%4)))
                route.append(Mark(.headland,-side*19,z+42,5))
            default:
                route.append(Mark(.headland,side*(15+Double(i%3)),z+7,2.8+Double(i%4)*0.54))
                route.append(Mark(.headland,-side*17,z+54,4.2))
            }
        }
        return route.sorted { $0.z < $1.z }
    }

    private static func coastReefs(_ route: inout [Mark], layout: CourseLayout, turn: Int, middle: Double, from: Double, lane: Double) {
        let side = turn.isMultiple(of:2) ? 1.0 : -1
        let blocked = lane == 0 ? side*4 : (abs(lane) >= 3 ? 0 : (lane < 0 ? 4.0 : -4.0))
        let line = from + (lane-from)*(middle-Double(turn*60)+10)/60
        let limit = 1.2 + Double(turn%3)*0.17
        let bank = blocked < lane ? -1.0 : 1.0
        let drift = layout.reefOffset(turn:turn,side:bank)
        let rock = bank * min(width+0.6,max(bank*blocked,bank*line+limit+1.1) + drift)
        route.append(Mark(.reef,rock,middle,limit))
        let outer = (lane >= 0 ? -1.0 : 1.0) * (6.2 + layout.reefOffset(turn:turn,side:side))
        if turn > 6 && turn%3 != 0 && abs(outer-rock) > 4.0 && abs(outer-line) > 2.7 {
            route.append(Mark(.reef,outer,middle,1.6))
        }
    }
}
