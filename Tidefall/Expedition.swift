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

extension Voyage {
    // One takeoff per 60 m turn. Reefs flank the arc instead of requiring
    // another jump as the board lands. A full-width wall owns its whole turn.
    static func jumpCenter(_ turn: Int) -> Double {
        if turn == 1 { return 72 }
        return Double(turn*60 + (turn.isMultiple(of:2) ? 20 : 17))
    }

    static func reefGate(_ route: inout [Mark], level: Level, turn: Int, from: Double, lane: Double,
                         gap: Double, radius: Double) {
        let z = jumpCenter(turn)
        let start = Double(turn*60-10)
        let t = (z-start)/60
        let line = turn == 1 ? 0 : from + (lane-from)*t
        let gold = level.forks.first { $0.exit == start }?.goldX ?? from
        let returnLine = gold + (lane-gold)*t
        for side in [-1.0,1.0] {
            // Leave room for the slalom, the coin trail and the crossing
            // back from the gold channel on the opposite bank.
            let margin = turn == 1 ? 2.45 : 1.1
            let edge = max(side*line,side*returnLine)
            let x = side * max(side*lane + gap,edge + radius + margin)
            if abs(x) <= width+0.6 {
                route.append(Mark(.reef,x,z,radius))
            }
        }
    }

    // Build once. Sorting and placing the route inside the physics loop would
    // waste time on the water, particularly on the tighter last few levels.
    static let expeditions: [[Mark]] = Level.allCases.map { level in
        if level == .coast { return course }
        if level == .ice { return iceCourse }
        let world = level.world
        var route = [Mark]()
        for (i,lane) in world.lanes.enumerated() {
            let z = Double(i*60)
            let from = world.lanes[max(0,i-1)]
            let crossing = world.barriers.contains(i)
            let middle = jumpCenter(i)
            if crossing {
                let slope = (lane-from)/60
                trail(&route,center:middle,x:from + (middle-z+10)*slope,slope:slope)
                route.append(Mark(.shelf,0,middle,Self.width))
            } else {
                placeCoins(in:&route,turn:i,from:from,to:lane)
            }
            for k in 1...3 {
                let t = Double(k)/3
                if !crossing || k == 3 {
                    route.append(Mark(.amber,from+(lane-from)*t,z+8+10*Double(k)))
                }
            }
            route.append(Mark(.current,lane,z+50))
            if let fork = level.forks.first(where: { $0.exit == z+50 }) {
                route.append(Mark(.reef,fork.goldX,fork.rockZ,Fork.radius-0.36))
            } else if level == .ruins && i == 13 {
                // The Aqueduct has a single pillar to the right of its coins.
                route.append(Mark(.reef,0,middle,1.31+0.04*level.difficulty))
            } else if i > 0 && !crossing {
                reefGate(&route,level:level,turn:i,from:from,lane:lane,
                         gap:5.35-0.19*level.difficulty,radius:1.31+0.04*level.difficulty)
            }
            let side = i.isMultiple(of:2) ? 1.0 : -1
            route.append(Mark(.headland,side*(15+Double(i%3)),z+7,2.8+Double(i%4)*0.54))
            route.append(Mark(.headland,-side*17,z+54,4.2))
        }
        return route.sorted { $0.z < $1.z }
    }
}
