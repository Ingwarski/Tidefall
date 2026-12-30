import Foundation

enum Screen { case harbor, drawing, riding, paused, outfitter, club, logbook, guide, settings }
enum Crash { case reef, animal, barrier, caught, icefall, breaker, lava }
enum Signal: Equatable { case spring, leap, settle, amber, current, rock, landfall, purchase, perfect, shortcut, breach, fracture, plunge, surge, blast, steam }
enum Gear: Int, CaseIterable {
    // The first six positions must keep their original save indices.
    case sling, board, fin, springs, magnet, guardRails
    case keel, trimmer, grip, foil, wax, booster
    case etching, braces, rudder, collector, charm, crest

    private var spec: (String,String,String) {
        switch self {
        case .sling: return ("Sling","arrow.up.right","+2 m/s at launch")
        case .board: return ("Hull","water.waves","−7.5% water drag")
        case .fin: return ("Fin","wind","Sharper turns")
        case .springs: return ("Springs","arrow.up.to.line","Jump 10% higher")
        case .magnet: return ("Magnet","scope","+0.5 m pickup range")
        case .guardRails: return ("Guard rails","shield.lefthalf.filled","+5 m barrier warning")
        case .keel: return ("Keel","arrow.triangle.turn.up.right.diamond","−20% turn drag")
        case .trimmer: return ("Trim tabs","arrow.left.and.right","+0.3 m current reach")
        case .grip: return ("Deck grip","target","+0.25 m landing aim")
        case .foil: return ("Hydrofoil","water.waves.and.arrow.up","+0.35 m wake reach")
        case .wax: return ("Surf wax","drop.fill","−20% jump cost")
        case .booster: return ("Jet fins","forward.fill","+0.5 m/s on currents")
        case .etching: return ("Trail inlay","circle.inset.filled","+1 per full coin trail")
        case .braces: return ("Cross braces","chevron.up.2","+1 per barrier cleared")
        case .rudder: return ("Gold rudder","arrow.triangle.branch","+2 per shortcut")
        case .collector: return ("Wake scoop","wind","+1 per 12 m of wake")
        case .charm: return ("Sun charm","sun.max.fill","+2 per perfect landing")
        case .crest: return ("Prow crest","flag.checkered","+5 per finish")
        }
    }
    var name: String { spec.0 }
    var symbol: String { spec.1 }
    var detail: String { spec.2 }
}
struct Journal: Codable, Equatable {
    var bank = 0, best = 0, passages = 0
    // Optional fields keep saves made before the Ice Passage readable.
    var extras: CollectionLog?
    var iceBest: Int?
    var lastLevel: Level?
    private var records: [Int:Int]?
    func best(for level: Level) -> Int {
        switch level {
        case .coast: return best
        case .ice: return iceBest ?? 0
        default: return records?[level.rawValue] ?? 0
        }
    }
    mutating func record(_ metres: Int, for level: Level) {
        guard metres > best(for:level) else { return }
        switch level {
        case .coast: best = metres
        case .ice: iceBest = metres
        default:
            if records == nil { records = [:] }
            records?[level.rawValue] = metres
        }
    }
    private static let finishes = [(0,"Driftwood"),(1,"Jade"),(8,"Copper"),(20,"Sapphire"),(40,"Sunfire")]
    var totalRanks: Int { rig.reduce(0,+) }
    var boardTier: Int {
        let ranks = totalRanks
        return Self.finishes.lastIndex { ranks >= $0.0 } ?? 0
    }
    var boardName: String { Self.finishes[boardTier].1 }
    var boardProgress: String {
        let next = boardTier+1
        guard next < Self.finishes.count else { return "\(totalRanks)/\(Gear.allCases.count*4) ranks" }
        let (threshold,finish) = Self.finishes[next]
        return "\(totalRanks)/\(threshold) ranks to \(finish)"
    }
    var trailBonus: Int { rank(.etching) }
    var shelfReward: Int { Voyage.shelfBonus + rank(.braces) }
    var shortcutReward: Int { Voyage.shortcutBonus + 2*rank(.rudder) }
    var wakeReward: Int { Voyage.wakeBonus + rank(.collector) }
    var rig = Array(repeating: 0, count: Gear.allCases.count)
    var music = true, effects = true, haptics = true

    static func load(_ store: UserDefaults) -> Self {
        guard let data = store.data(forKey: "tidefall.v1"),
              var book = try? JSONDecoder().decode(Journal.self, from: data),
              (0...99999999).contains(book.bank), (0...Int(Voyage.goal)).contains(book.best),
              (0...Int(Voyage.goal)).contains(book.iceBest ?? 0),
              (0...99999999).contains(book.passages), [3, 6, Gear.allCases.count].contains(book.rig.count),
              book.rig.allSatisfy({ (0...4).contains($0) }) else { return Self() }
        // Expand either legacy layout without dropping ranks, records or preferences.
        book.rig += Array(repeating:0,count:Gear.allCases.count-book.rig.count)
        book.records = book.records?.filter { key, value in
            (3...Level.allCases.count).contains(key) && (0...Int(Voyage.goal)).contains(value)
        }
        return book
    }
    func save(_ store: UserDefaults) {
        store.set(try? JSONEncoder().encode(self), forKey: "tidefall.v1")
    }
    func rank(_ item: Gear) -> Int { rig[item.rawValue] }
    var pickupRange: Double { 1.65 + 0.5 * Double(rank(.magnet)) }
    func cost(_ item: Gear) -> Int? {
        let n = rank(item)
        return n < 4 ? [12, 30, 55, 85][n] : nil
    }
    mutating func buy(_ item: Gear) -> Bool {
        guard let price = cost(item), bank >= price else { return false }
        bank -= price
        rig[item.rawValue] += 1
        return true
    }
}

struct Mark {
    enum Kind { case amber, coin, current, reef, headland, shelf }
    let kind: Kind
    let x, z: Double
    let size: Double
    let coinIndex: Int
    var coinHeight: Double { Voyage.coinHeights[coinIndex] }
    var trailCenter: Double { z - Double(coinIndex - Voyage.coinHeights.count/2) * Voyage.coinSpacing }
    init(_ kind: Kind, _ x: Double, _ z: Double, _ size: Double = 1, coinIndex: Int = 0) {
        self.kind = kind
        self.x = x
        self.z = z
        self.size = size
        self.coinIndex = coinIndex
    }
}

struct Voyage {
    static let coinValue = 2
    static let coinHeights = [0.40, 0.97, 1.36, 0.97, 0.40]
    static let coinSpacing = 4.0
    static let goal = 1500.0
    static let shores = ["Fern Strait", "Thunder Arch", "Ember Reach"]
    static let width = 7.5
    // The first jump is straight. Later trails take a line between currents.
    // Every coin has its own crossing plane in both physics and rendering.
    static func trail(_ list: inout [Mark], center: Double, x: Double, slope: Double) {
        for i in coinHeights.indices {
            let dz = Double(i - coinHeights.count/2) * coinSpacing
            list.append(Mark(.coin, x + slope*dz, center + dz, coinIndex:i))
        }
    }

    static let shelfBonus = 5

    let layout: CourseLayout
    let marks: [Mark]
    var level: Level { layout.level }
    var variant: Int { layout.variant }
    var forks: [Fork] { layout.forks }
    var wakes: [Wake] { layout.wakes }
    init(level: Level = .coast, variant: Int = 0) {
        layout = CourseLayout(level,variant:variant)
        marks = Self.expedition(layout)
    }
    var night = false, newBestTime = false
    var board = Legend.classic
    var peril = PerilRun()
    private(set) var pattern = 0
    var nearMisses = 0, trickCount = 0
    var charged = false
    var enteredCaves = Set<Int>(), crystals = Set<Int>()
    var toast = "", toastTime = 0.0, burstTime = 0.0
    var trick: Trick?
    var trickStart = 0.0
    var ghost: GhostPose?
    var split: Double?
    var stamps = [Mission]()
    var distance = 0.0, speed = 0.0, x = 0.0, target = 0.0, lateral = 0.0
    var altitude = 0.0, vertical = 0.0, time = 0.0
    var clearance = 0.0
    var impact = 0.0, boost = 0.0, splash = 0.0, glint = 0.0
    var perfectLandings = 0, shortcuts = 0
    var perfectFlash = 0.0, shortcutFlash = 0.0, wakeMetres = 0.0
    private(set) var onShortcut = false
    var earned = 0, chain = 0, longest = 0, reefs = 0, passed = 0
    var airCoins = 0, lastCoins = 0
    var coinFlash = 0.0
    private(set) var lastTrail: Double?
    private(set) var lastShelf: Double?
    var trailOverShelf: Bool { lastTrail != nil && lastShelf == lastTrail }
    private(set) var completeTrails = 0
    private(set) var rig = Journal()
    var shelfReward: Int { rig.shelfReward }
    var wakeReward: Int { rig.wakeReward }
    var shortcutReward: Int { rig.shortcutReward }
    var lastTrailAmber: Int { lastCoins * Self.coinValue + (lastCoins == Self.coinHeights.count ? rig.trailBonus : 0) }
    var coinAmber: Int { airCoins * Self.coinValue + completeTrails * rig.trailBonus }
    var currentRadius: Double { level.currentRadius + Double(rig.rank(.trimmer))*0.3 }
    var wakeWidth: Double { Wake.halfWidth + Double(rig.rank(.foil))*0.35 }
    // Keep all four grip steps useful even when a course has narrow
    // currents. The perfect landing target must always fit on the pad.
    var aimWidth: Double {
        min(Self.landingWidth,level.currentRadius - 1) + 0.25*Double(rig.rank(.grip))
    }
    private(set) var jumping = false
    var shelvesCleared = 0
    var clearedShelf = false
    var finished = false
    private(set) var crash: Crash?
    // Balance follows the rider's weight shift. It can settle after a key
    // release without adding any drift to the board itself.
    private(set) var carve = 0.0
    private(set) var impactSpeed = 0.0
    static let crashDuration = 1.08
    private(set) var crashTime = 0.0
    var animatingCrash: Bool { crash != nil && crashTime < Self.crashDuration }
    mutating func advanceCrash(_ dt: Double) {
        guard animatingCrash else { return }
        crashTime = min(Self.crashDuration,crashTime+dt)
        impact = max(0,0.65-crashTime)
    }
    var zone: Int { min(2, Int(distance/500)) }
    var shore: String { level.shores[zone] }
    var nextShore: String { zone + 1 < level.shores.count ? level.shores[zone+1] : "Finish" }
    var metresToNext: Int { Int(ceil(Double(zone+1)*500 - distance)) }
    // Aim the apex near the middle of the row. Leave time to take the last
    // coin on descent, even when the player jumps the instant the cue appears.
    private var takeoffLead: Double {
        let halfLength = Double(Self.coinHeights.count/2) * Self.coinSpacing
        return max(0.54 * (speed-1), min(0.67 * (speed-1), 0.92 * (speed-1.3) - halfLength))
    }

    // Suppress a takeoff cue while a boost pad is still between us and the trail.
    // A shelf carries its own jump cue, even when the coins are off to one side.
    enum CoinCue: Equatable {
        case approach(Int), left, right, jump, jumpLeft, jumpRight
        var takeoff: Bool { self == .jump || self == .jumpLeft || self == .jumpRight }
    }
    func coinCue(gear: Journal) -> CoinCue? {
        guard !finished, altitude == 0, vertical == 0, speed > 4.6 else { return nil }
        var beforeCurrent = false
        for mark in marks[passed...] {
            let ahead = mark.z - distance
            if ahead > min(64, speed*1.7) { break }
            if mark.kind == .current { beforeCurrent = true }
            guard mark.kind == .coin else { continue }
            let center = mark.trailCenter - distance
            if center < 0.20*speed { return nil }
            let takeoff = !beforeCurrent && center <= takeoffLead
            let gap = abs(x-mark.x) - gear.pickupRange
            if gap >= 0 {
                // In a fast turn, allow the rider to steer into the coins in
                // midair. Waiting for perfect alignment can miss the whole jump.
                guard !beforeCurrent, gap <= max(0, ahead/speed-0.10)*(12+1.7*Double(gear.rank(.fin))) else { return nil }
                if takeoff { return x > mark.x ? .jumpLeft : .jumpRight }
                return x > mark.x ? .left : .right
            }
            if takeoff { return .jump }
            // A slow rider can reach the first coin before takeoff. Do not
            // restart the countdown for every remaining coin in that row.
            return mark.coinIndex == 0 ? .approach(Int(ceil(ahead))) : nil
        }
        return nil
    }
    // Keep the takeoff prompt, but leave steering instructions to the
    // danger warning when the coin trail points into the strike zone.
    func guidedCoinCue(gear: Journal) -> CoinCue? {
        let cue = coinCue(gear:gear)
        guard strikeWarning != nil else { return cue }
        return cue?.takeoff == true ? .jump : nil
    }

    var jumpWindow: Bool { jumpTarget != nil }
    var shelfAhead: Bool { jumpTarget == .shelf }
    // Give the rider time to line up before the shorter, speed-dependent jump cue.
    var shelfWarning: Int? {
        guard level.barrierCount > 0, !finished, altitude == 0, vertical == 0, speed > 4.6 else { return nil }
        for mark in marks[passed...] {
            let ahead = mark.z - distance
            if ahead > min(60, 2.1 * speed) + 5*Double(rig.rank(.guardRails)) { break }
            if mark.kind == .shelf { return ahead > takeoffLead ? Int(ceil(ahead)) : nil }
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
            if mark.kind == .shelf && ahead > takeoffLead { continue }
            // Use the gold lane's timing instead of flashing a normal reef cue first.
            if mark.kind == .reef, let fork = upcomingFork,
               mark.z == fork.rockZ, mark.x == fork.goldX, !shortcutJump { continue }
            if (mark.kind == .reef || mark.kind == .shelf) && ahead >= 0.2*speed &&
                abs(x-mark.x) < mark.size+0.36 { return mark.kind }
        }
        return nil
    }
    var arrived: Bool { distance >= Self.goal }
    var haul: Int { earned + Int(distance / 45) + (arrived ? 25 + 5*rig.rank(.crest) : 0) }
    var speedKPH: Int { Int((forwardSpeed * 3.6).rounded()) }
    static func tension(_ seconds: Double) -> Double {
        let t = seconds.truncatingRemainder(dividingBy: 2.4)
        return min(1, min(t, 2.4-t)/1.05)
    }
    mutating func launch(_ power: Double, gear: Journal, pattern: Int? = nil, variant: Int? = nil) {
        let strikes = pattern ?? DisasterStrike.draw(level,after:self.pattern)
        let course = variant ?? CourseLayout.draw(after:self.variant)
        self = Voyage(level:level,variant:course)
        self.pattern = strikes
        rig = gear
        board = gear.legend
        night = gear.collection.moonlight && gear.best(for:level) == Int(Self.goal)
        speed = 16 + min(1, max(0, power))*13 + Double(gear.rank(.sling))*2
        vertical = 3.1 + power*2.2
        boost = 0.36
    }
    mutating func steer(_ position: Double) {
        target = min(Self.width, max(-Self.width, position))
    }
    mutating func jump() -> Bool {
        guard !finished, altitude == 0, vertical == 0, speed > 4 else { return false }
        jumping = true
        vertical = 6.8
        speed -= 0.65 * (1 - 0.2*Double(rig.rank(.wax)))
        return true
    }
    // Stop the fixed-step loop at the contact plane. Session banks this ride
    // through its existing single-use ticket, just as for running out of speed.
    private mutating func wipeout(_ cause: Crash, at z: Double) -> [Signal] {
        impactSpeed = forwardSpeed
        crash = cause
        distance = z
        impact = 0.65
        speed = 0
        lateral = 0
        chain = 0
        onShortcut = false
        finished = true
        return [.rock]
    }

    mutating func step(_ dt: Double, gear: Journal) -> [Signal] {
        guard !finished, dt > 0 else { return [] }
        var cues = [Signal]()
        time += dt
        toastTime = max(0,toastTime-dt)
        burstTime = max(0,burstTime-dt)
        impact = max(0, impact-dt)
        clearance = max(0,clearance-dt)
        if clearance == 0 { clearedShelf = false }
        boost = max(0, boost-dt)
        splash = max(0, splash-dt)
        glint = max(0, glint-dt)
        coinFlash = max(0, coinFlash-dt)
        perfectFlash = max(0, perfectFlash-dt)
        shortcutFlash = max(0, shortcutFlash-dt)
        var landedJump = false
        let fin = Double(gear.rank(.fin))
        let maxRate = 12 + 1.7*fin
        let line = x
        let desired = min(maxRate, max(-maxRate, (target-x)*(6+fin)))
        lateral += (desired-lateral)*(1-exp(-dt*(10+fin)))
        x = min(Self.width, max(-Self.width, x+lateral*dt))
        let load = (0.58*desired + 0.42*lateral)/maxRate
        carve += (load-carve)*(1-exp(-dt*19))
        if altitude > 0 || vertical > 0 {
            vertical -= 12.8*dt
            // Scale the jump arc, leaving its duration and the launch unchanged.
            let lift = jumping ? 1 + 0.10 * Double(gear.rank(.springs)) : 1
            altitude += dt*vertical*lift
            if altitude <= 0 {
                altitude = 0
                vertical = 0
                landedJump = jumping
                jumping = false
                splash = 0.45
                cues.append(.settle)
            }
        }
        // Resistive drag, a small cost for pushing water aside, and reduced drag in flight.
        let drag = (0.66 + speed*speed*0.00135) * (1 - Double(gear.rank(.board))*0.075) * level.waterDrag
        let loss = altitude > 0 ? drag*0.58 : drag + abs(lateral)*0.028*(1 - 0.20*Double(gear.rank(.keel)))
        let wake = ridingWake ? activeWake : nil
        speed = min(38, max(0, speed + dt*((wake == nil ? 0 : 4.2)-loss)))
        let previous = distance
        if onShortcut, let fork = upcomingFork, abs(x - fork.goldX) >= Fork.radius {
            onShortcut = false
        }
        distance = min(Self.goal, distance + forwardSpeed*dt)
        if let contact = strikeContact(from:previous,line:line,cues:&cues) {
            x = contact.x
            return wipeout(contact.strike.crash,at:contact.strike.z)
        }
        // The animal crosses near the first pad of its wake. Check its
        // actual silhouette before crediting another step of wake riding.
        if let animal = activeWake, previous < animal.crossing, distance >= animal.crossing {
            if animal.touches(x, altitude:altitude) {
                return wipeout(.animal,at:animal.crossing)
            }
            skim(animal,cues:&cues)
        }
        for wave in wakes where previous < wave.start-38 && distance >= wave.start-38 {
            cues.append(.breach)
        }
        if landedJump { checkLanding(&cues) }
        let route = marks
        while !finished, passed < route.count, route[passed].z <= distance {
            let m = route[passed]
            passed += 1
            let error = abs(x-m.x)
            switch m.kind {
            case .coin where error < gear.pickupRange && altitude >= m.coinHeight:
                // Missing one leaves every later pickup in the trail available.
                if lastTrail != m.trailCenter {
                    lastTrail = m.trailCenter
                    lastCoins = 0
                }
                airCoins += 1
                lastCoins += 1
                earned += Self.coinValue
                if lastCoins == Self.coinHeights.count {
                    completeTrails += 1
                    earned += rig.trailBonus
                }
                coinFlash = 1.0
                glint = 0.28
                cues.append(.amber)
            case .amber where error < gear.pickupRange:
                earned += 1
                glint = 0.28
                cues.append(.amber)
            case .current:
                let shortcut = onShortcut && forks.contains { $0.exit == m.z && abs(x-$0.goldX) < Fork.radius }
                onShortcut = false
                if shortcut || (error <= currentRadius && altitude < 0.85) {
                    chain += 1
                    longest = max(chain, longest)
                    boost = 0.8
                    speed = min(38, speed + 3.5 + 0.5*Double(rig.rank(.booster)) + min(1.8, Double(chain)*0.35))
                    earned += min(chain, 4)
                    if shortcut {
                        shortcuts += 1
                        earned += shortcutReward
                        shortcutFlash = 1.3
                        cues.append(.shortcut)
                    } else { cues.append(.current) }
                } else { chain = 0 }
            case .reef, .shelf:
                guard error < m.size+0.36 else { break }
                if altitude >= 0.94 {
                    if let fork = upcomingFork, m.z == fork.rockZ, m.x == fork.goldX {
                        onShortcut = true
                    }
                    clearance = 1.05
                    clearedShelf = m.kind == .shelf
                    if clearedShelf {
                        lastShelf = m.z
                        shelvesCleared += 1
                        earned += shelfReward
                        glint = 0.28
                        cues.append(.amber)
                    }
                    break
                }
                reefs += 1
                cues += wipeout(m.kind == .shelf ? .barrier : .reef,at:m.z)
            default: break
            }
        }
        // Measure only the distance actually travelled, after any impact
        // truncated this step. A bonus just beyond the barrier is out of reach.
        if let wake {
            let prior = wakeAmber
            wakeMetres += min(wake.end, distance) - previous
            if wakeAmber > prior {
                earned += wakeAmber - prior
                glint = 0.28
                cues.append(.amber)
            }
        }
        if finished { return cues }
        if landedJump { landTrick(&cues) }
        if explore(from:previous,dt:dt,cues:&cues) {
            return cues + wipeout(.caught,at:distance)
        }
        if speed < 3.5 || arrived {
            finished = true
            speed = 0
            cues.append(.landfall)
        }
        return cues
    }
}
