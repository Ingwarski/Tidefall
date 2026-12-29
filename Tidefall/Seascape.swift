import SwiftUI
import ImageIO

final class Artwork {
    static let shared = Artwork()
    static func load(_ name: String, _ ext: String) -> CGImage {
        #if os(macOS)
        let url = Bundle.main.url(forResource: name, withExtension: ext)
            ?? URL(fileURLWithPath: "Tidefall/Resources/Art/\(name).\(ext)")
        #else
        let url = Bundle.main.url(forResource: name, withExtension: ext)!
        #endif
        let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately:true] as CFDictionary)!
    }
    private var crossing: Int?
    private var bays: [CGImage] = []
    private let lock = NSLock()
    func bay(_ zone: Int) -> CGImage {
        lock.lock()
        defer { lock.unlock() }
        let course = zone / 3
        if course != crossing {
            if course < 2 {
                let names = course == 0 ? ["dawn", "storm", "ember"] : ["fjord", "vault", "aurora"]
                bays = names.map { Self.load($0,"jpg") }
            } else {
                let sheet = Self.load(World.all[course].art,"jpg")
                // Leave a small gutter at the seams for mipmap filtering.
                bays = (0..<3).map { row in
                    sheet.cropping(to:CGRect(x:0,y:row*512+3,width:1024,height:506))!
                }
            }
            crossing = course
        }
        return bays[zone % 3]
    }
    static let waterlines = [
        0.562,0.535,0.517, 0.514,0.497,0.486, 0.602,0.640,0.542,
        0.600,0.660,0.644, 0.593,0.606,0.522, 0.577,0.615,0.557,
        0.634,0.590,0.578, 0.510,0.560,0.610, 0.570,0.630,0.504, 0.557,0.528,0.550
    ]
    static let suns = [
        0.655,0.504,0.59, 0.604,0.51,0.665, 0.55,0.50,0.52,
        0.50,0.50,0.50, 0.59,0.50,0.53, 0.50,0.51,0.52,
        0.50,0.50,0.50, 0.50,0.50,0.50, 0.50,0.51,0.50, 0.60,0.51,0.51
    ]
    let islands: [Level:CGImage] = {
        let atlas = load("islands","png")
        let order: [Level] = [.canyon,.ruins,.tempest,.geode,.caldera,.comet]
        let tops = [33,76,35,572,625,559]
        return Dictionary(uniqueKeysWithValues:order.enumerated().map { i,level in
            let end = i < 3 ? 454 : 952
            let rect = CGRect(x:(i%3)*512,y:tops[i],width:512,height:end-tops[i])
            return (level,atlas.cropping(to:rect)!)
        })
    }()
    let barriers: [Level:CGImage] = {
        let atlas = load("barriers","png")
        let order: [Level] = [.mangrove,.canyon,.ruins,.tempest,.geode,.caldera]
        let bands = [(76,222),(296,422),(475,627),(646,831),(859,1019),(1083,1199)]
        var cutouts = [Level:CGImage]()
        for (level,(top,base)) in zip(order,bands) {
            cutouts[level] = atlas.cropping(to:CGRect(x:0,y:top,width:1254,height:base-top))
        }
        cutouts[.comet] = cutouts[.caldera]
        return cutouts
    }()
    let rider = load("rider", "png"), reef = load("reef", "png")
    lazy var ghost: CGImage = {
        let bounds = CGRect(x:0,y:0,width:rider.width,height:rider.height)
        let c = CGContext(data:nil,width:rider.width,height:rider.height,bitsPerComponent:8,bytesPerRow:0,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(rider,in:bounds)
        c.setBlendMode(.sourceAtop)
        c.color(0.27,0.96,1,0.72)
        c.fill(bounds)
        return c.makeImage()!
    }()
    let giants: [CGImage] = {
        let atlas = load("giants","png")
        precondition(atlas.width == 1254 && atlas.height == 1254)
        return [(0,399),(430,395),(865,385)].map { top,height in
            atlas.cropping(to:CGRect(x:0,y:top,width:1254,height:height))!
        }
    }()
    let hazards: [CGImage] = {
        let atlas = load("hazards","png")
        return [(0,0,624,620),(630,0,624,620),(0,636,622,614),(630,635,624,616)].map { x,y,w,h in
            atlas.cropping(to:CGRect(x:x,y:y,width:w,height:h))!
        }
    }()
    let carves: [CGImage] = {
        let atlas = load("carves","png")
        return (0..<9).map { i in
            atlas.cropping(to:CGRect(x:i%3*418,y:i/3*418,width:418,height:418))!
        }
    }()
    lazy var calving = Self.load("calving","png")
    private lazy var impacts = Self.load("strikes","png")
    lazy var breaker = impacts.cropping(to:CGRect(x:0,y:0,width:887,height:815))!
    lazy var bomb = impacts.cropping(to:CGRect(x:895,y:24,width:879,height:842))!
    let aerials: [CGImage] = {
        let atlas = load("aerials","png")
        return (0..<4).map { i in
            atlas.cropping(to:CGRect(x:i%2*627,y:i<2 ? 0 : 614,width:627,height:i<2 ? 614 : 640))!
        }
    }()
    let bergs: [CGImage] = {
        let atlas = load("bergs","png")
        precondition(atlas.width == 1280 && atlas.height == 558, "Incorrect ice atlas dimensions")
        return [(6,300,389), (407,76,434), (854,114,423)].map { x, y, width in
            atlas.cropping(to:CGRect(x:x,y:y,width:width,height:445-y))!
        }
    }()
    // Tint the ice once for the moonlit strait, keeping the foreground opaque.
    lazy var moonlit = bergs.map { ice -> CGImage in
        let rect = CGRect(x:0,y:0,width:ice.width,height:ice.height)
        let c = CGContext(data:nil,width:ice.width,height:ice.height,bitsPerComponent:8,
                          bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(ice,in:rect)
        c.setBlendMode(.sourceAtop)
        c.setFillColor(red:0.02,green:0.11,blue:0.26,alpha:0.34)
        c.fill(rect)
        return c.makeImage()!
    }
    let stacks: [CGImage] = {
        let atlas = load("stacks", "png")
        return [(3,102,456), (464,0,419), (896,76,320)].map { x, y, width in
            atlas.cropping(to: CGRect(x:x, y:y, width:width, height:519-y))!
        }
    }()
}

extension CGContext {
    func place(_ image: CGImage, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        saveGState()
        translateBy(x: x, y: y+h)
        scaleBy(x: 1, y: -1)
        draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        restoreGState()
    }
    func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) {
        fillEllipse(in: CGRect(x:x-rx, y:y-ry, width:rx*2, height:ry*2))
    }
    func polygon(_ p: [CGPoint]) {
        beginPath()
        addLines(between: p)
        closePath()
        fillPath()
    }
    func color(_ r: Double, _ g: Double, _ b: Double, _ a: Double) {
        setFillColor(red:r, green:g, blue:b, alpha:a)
    }
}

struct OceanFrame {
    let zone: Int
    let optics, movement, viewport, fork, wake, landscape, lanes, encounter, atmosphere: SIMD4<Float>
}

struct Seascape: View {
    static let ocean = OceanRenderer(loadBay: Artwork.shared.bay)
    let ride: Voyage
    let clock: Double
    let title: Bool
    let tension: Double
    let still: Bool
    var live = false
    var boardTier = 0

    var body: some View {
        GeometryReader { geo in
            let scene = Camera(run:ride, time:clock, title:title, tension:tension, quiet:still,
                               w:geo.size.width, h:geo.size.height, boardTier:boardTier)
            ZStack {
                if (!title || ride.night), let renderer = Self.ocean {
                    if live {
                        OceanLayer(frame:scene.frame, renderer:renderer)
                    } else if let image = renderer.snapshot(scene.frame, width:Int(geo.size.width*1.5),
                                                             height:Int(geo.size.height*1.5)) {
                        Image(decorative:image, scale:1).resizable()
                    }
                } else {
                    Canvas(opaque:true) { context, _ in
                        context.withCGContext { scene.coast($0) }
                    }
                }
                Canvas { context, _ in
                    context.withCGContext { scene.draw($0) }
                }
            }
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// The camera follows a fraction of each turn, keeping a straight launch centered.
// Distance, height and the coordinates of every collision surface are measured in metres.
struct Camera {
    let run: Voyage
    let time: Double
    let title: Bool
    let tension: Double
    let quiet: Bool
    let w,h: Double
    var boardTier = 0
    var art: Artwork { .shared }
    var polar: Bool { run.level.isPolar }
    var bay: Int { (run.level.rawValue-1)*3 + run.zone }
    var bob: Double { quiet ? 0 : sin(1.75*time) * h * 0.0035 }
    var horizon: Double { h*(title ? 0.56 : 0.425) + bob - (quiet ? 0 : run.altitude*h*0.014) }
    // Keep the vanishing point and the water aligned with the board at neutral.
    var center: Double { title && w >= h ? w*0.557 : w*0.5 }
    var zoom: Double { min(h*0.99,w*0.56) * (quiet ? 1 : 1 - run.boost*0.085) }
    var cameraX: Double { run.x * 0.73 }
    var tail: Double { title ? h*(0.917+tension*0.048) : h*0.849 }
    var wakeOffset: Double { quiet ? 0 : sin(run.distance*0.36 + time*2.3)*0.006*h }
    var jumpScale: Double { h*0.112 }
    func hazardVerticalScale(depth: Double) -> Double {
        // The camera crops horizontally on a tablet. Near contact, ice,
        // animals and the board must still use the same vertical metres on any screen.
        let t = min(1,max(0,depth/18))
        let focal = jumpScale*9.6
        return (focal + (zoom-focal)*t*t*(3-2*t))/(9.6+depth)
    }
    func project(_ x: Double, _ z: Double) -> CGPoint {
        let ratio = 9.6 / (z + 9.6)
        return CGPoint(x:center + (x-cameraX)*zoom*ratio/9.6, y:horizon + (tail-horizon)*ratio)
    }

    private var transition: Double {
        let t = min(1,max(0,(run.distance - Double(run.zone)*500-415)/85))
        return t*t*(3-2*t)
    }
    private var flash: Double {
        guard !quiet && (run.level == .tempest || (run.level == .coast && run.zone == 1)) else { return 0 }
        let t = time.truncatingRemainder(dividingBy: 8.6)
        return 0.15 * (max(0, 1-abs(t-1.55)*16) + max(0, 1-abs(t-1.8)*8))
    }
    var frame: OceanFrame {
        let turn = run.forks.first { $0.exit+5 > run.distance && $0.entrance-run.distance < 100 }
        let swell = run.wakes.first { $0.end+5 > run.distance && $0.start-run.distance < 85 }
        let next = run.zone == 2 ? bay : bay + 1
        let anchors: [Float] = [0.54,0.58,0.43,0.60,0.51,0.54]
        return OceanFrame(zone:bay,
            optics:SIMD4(Float(w),Float(h),Float(horizon),Float(tail)),
            movement:SIMD4(Float(run.distance),Float(cameraX),Float(zoom),Float(time.truncatingRemainder(dividingBy:4096))),
            viewport:SIMD4(Float(bay),Float(transition),quiet ? 0.4 : 1,Float(flash)),
            fork:turn.map { SIMD4(Float($0.entrance),Float($0.exit),Float($0.safeX),Float($0.goldX)) } ?? .zero,
            wake:swell.map { SIMD4(Float($0.first),Float($0.from),Float($0.to),Float(run.wakeWidth)) } ?? .zero,
            landscape:SIMD4(Float(Artwork.waterlines[bay]),Float(Artwork.waterlines[next]),
                            Float(Artwork.suns[bay]),Float(Artwork.suns[next])),
            lanes:SIMD4(Float(run.currentRadius),Float(Fork.radius),
                        bay < 6 ? anchors[bay] : 0.5,next < 6 ? anchors[next] : 0.5),
            encounter:swell.map { SIMD4(Float($0.crossing),Float($0.tail),Float($0.direction),
                                        Float(Wake.boardRadius)) } ?? .zero,
            atmosphere:SIMD4(run.night ? 1 : 0,Float(run.eventIntensity),Float(run.event.rawValue),0))
    }
    func coast(_ c: CGContext) {
        c.interpolationQuality = .high
        backdrop(c, bay)
        if run.zone < 2, transition > 0 {
            c.saveGState()
            c.setAlpha(transition)
            backdrop(c, bay+1)
            c.restoreGState()
        }
        if !title {
            // A non-Metal device still gets distance-anchored crests in perspective.
            for i in 0..<640 {
                let n = Double(i)
                let u = n*29.31 - run.distance + time*0.76
                let depth = u - floor((u+3.4)/42)*42
                let loc = project(25*sin(n*135.8),depth)
                let unit = zoom/(9.6+depth)
                guard loc.x > -unit, loc.x < w+unit else { continue }
                let alpha = 0.09 + 0.05*cos(n*139.6+time*2.7)
                c.color(0.74,0.88,0.93,alpha)
                c.oval(loc.x, loc.y, (0.58+0.47*sin(n*98.4))*unit, unit*0.021)
            }
        }
        if flash > 0 {
            c.color(0.72,0.86,1,flash)
            c.fill(CGRect(x:0,y:0,width:w,height:h))
        }
    }

    private func backdrop(_ c: CGContext, _ zone: Int) {
        let plate = art.bay(zone)
        let waterline = Artwork.waterlines[zone]
        let approach = max(0,run.distance-Double(zone % 3)*500)/500
        let f = title ? 1.036 : 1.055 / (1 - approach*0.315)
        let width = max(w,h*(title ? 1.83 : 1.66))*f
        let bias = polar ? 0.63 : (zone == 0 ? 0.66 : 0.42)
        let x = (w-width)*bias - cameraX*w*0.0025
        let skyH = max(horizon+1,h*waterline*(title ? 1.03 : 0.90)*f)
        // Pin the photographed waterline to the same horizon in every part of the course.
        c.saveGState()
        c.clip(to:CGRect(x:0,y:0,width:w,height:ceil(horizon)+1))
        c.place(plate, x, horizon-skyH, width, skyH/waterline)
        c.restoreGState()
        c.saveGState()
        c.clip(to:CGRect(x:0,y:floor(horizon),width:w,height:h))
        let fullH = (h-horizon+1)/(1-waterline)
        c.place(plate, x, horizon-waterline*fullH, width, fullH)
        c.restoreGState()
    }

    func draw(_ c: CGContext) {
        c.saveGState()
        if !quiet, run.impact > 0.3 { c.translateBy(x:sin(time*94)*h*run.impact*0.01, y:0) }
        if !title { shoreline(c) }
        drift(c)
        if !quiet && !polar { flight(c) }
        if !title {
            if run.eventIntensity > 0 {
                disaster(c,wave:art.hazards[2],ice:art.hazards[3],volcano:art.islands[.caldera])
            }
            if run.underground { grotto(c) }
            // A previous block can still pass the camera as the next one breaks free.
            var blocks = run.strikes.filter { (-5...DisasterStrike.warning).contains($0.z-run.distance) }
            var animal = run.wakes.first { run.distance > $0.start-82 && run.distance < $0.crossing+8 }
            for fork in run.forks where fork.exit >= run.distance && fork.entrance-run.distance < 90 {
                gate(c,fork)
            }
            // Painter's order, farthest first. Cues disappear at the same plane as collision.
            let route = run.marks
            let end = min(route.count, run.passed+32)
            for i in (run.passed..<end).reversed() {
                let m = route[i], z = m.z-run.distance
                guard z < 174 else { continue }
                while let strike = blocks.last, z < strike.z-run.distance {
                    disasterStrike(c,strike)
                    blocks.removeLast()
                }
                // Near pickups can pass in front of the animal. Distant
                // reefs and amber stay behind its body throughout a breach.
                if let wave = animal, z < depth(of:wave) {
                    giant(c,wave)
                    animal = nil
                }
                let p = project(m.x,z)
                let unit = zoom/(9.6+z)
                guard p.x > -unit*m.size*2, p.x < w+unit*m.size*2 else { continue }
                c.saveGState()
                c.setAlpha(min(1, (174-z)/72))
                c.translateBy(x:p.x, y:p.y)
                c.scaleBy(x:unit,y:unit)
                switch m.kind {
                case .shelf: shelf(c, m.size)
                case .reef,.headland:
                    if m.kind == .headland {
                        // A low skerry or group of linked stacks off the racing line.
                        let height = 0.72 + 0.41*sin(m.z)
                        c.scaleBy(x:1,y:height)
                        c.saveGState()
                        c.translateBy(x:m.size*0.87, y:-0.07)
                        rock(c,m.size*0.48,false,m.x>0)
                        c.restoreGState()
                    }
                    rock(c, m.size, m.kind == .reef, m.x < 0)
                case .amber: amber(c, i)
                case .coin: coin(c, m)
                case .current:
                    c.scaleBy(x:run.currentRadius / 2.25,y:1)
                    current(c)
                }
                c.restoreGState()
            }
            for strike in blocks.reversed() { disasterStrike(c,strike) }
            if let wave = animal { giant(c,wave) }
            if run.caveVisible || run.underground { treasureTrail(c) }
            if run.event == .shark { chase(c) }
            if let ghost = run.ghost { echo(c,ghost) }
        }
        if !quiet { weather(c) }
        surfer(c)
        if !title, run.impact > 0 {
            c.color(0.96,0.24,0.09,run.impact*0.26)
            c.fill(CGRect(x:0,y:0,width:w,height:h))
        }
        c.restoreGState()
    }

    // Place each stack once in the world. Near the board its base moves down
    // and outward, while the skyline behind it approaches much more slowly.
    private func shoreline(_ c: CGContext) {
        let first = Int(run.distance / 23)
        for i in stride(from:first+9, through:first, by:-1) {
            let n = Double(i)
            let side = i.isMultiple(of:2) ? 1.0 : -1.0
            let worldZ = n*23 + 9 + 7*sin(3.78*n)
            let z = worldZ - run.distance
            guard z > -2 && z < 183 else { continue }
            let coast = min(2,Int(worldZ/500))
            let t = Int(11+10*cos(n*16.4)) % 5
            let type = polar ? [[0,1,0,2,0],[1,1,0,2,1],[2,0,1,0,2]][coast][t]
                             : [[0,0,2,1,0], [1,2,1,0,2], [2,2,0,2,1]][coast][t]
            let width = 17.4 + 5.3*cos(n*6.9)
            let aspect = polar ? [0.32,0.85,0.78][type] : [0.47,1.13,0.96][type]
            let height = width * aspect * (1+0.24*cos(n*23.01))
            let x = side * (29 + width*0.5 + 8.5*sin(n*4.07))
            let origin = project(x,z)
            let scale = zoom/(9.6+z)
            guard origin.x + width*scale > 0, origin.x - width*scale < w else { continue }
            let mist = max(0,min(1,(183-z)/128))
            c.saveGState()
            c.translateBy(x:origin.x, y:origin.y)
            c.scaleBy(x:scale * (sin(n*1.86) < 0 ? -1 : 1), y:scale)
            // Space tall landmarks out between low skerries, with different
            // rhythms on either bank so the two sides never form a mirror.
            let image: CGImage
            if polar {
                image = coast == 2 ? art.moonlit[type] : art.bergs[type]
            } else if let landmark = art.islands[run.level] {
                if i % 5 == 1 || i % 5 == 4 {
                    image = landmark
                } else if run.level == .ruins || (run.level == .comet && coast != 1) {
                    image = art.stacks[type]
                } else {
                    image = art.islands[.tempest]!
                    c.scaleBy(x:1,y:0.35+0.23*abs(sin(n)))
                }
            } else {
                image = art.stacks[type]
            }
            c.setAlpha(0.27*mist)
            c.color(0.01,0.055,0.058,0.8)
            c.oval(0,0.16,width*0.56,width*0.041)
            // The reflection is split into short broken bands on the swell.
            c.saveGState()
            c.scaleBy(x:1,y:-0.46)
            let band = height/10
            for j in 0..<7 {
                let a = Double(j)
                c.saveGState()
                c.setAlpha((0.38 - 0.052*a)*mist)
                c.clip(to:CGRect(x:-width*0.6,y:-(a+1)*band,width:width*1.2,height:band))
                let ripple = sin(n+time*4.7+a*2.3)*width*0.004*(1+a)
                c.place(image,-width*0.5+ripple,-height,width,height)
                c.restoreGState()
            }
            c.restoreGState()
            c.setAlpha(mist * (2-mist))
            c.place(image,-width*0.5, -height+0.045,width,height)
            for k in 0..<32 {
                let u = Double(k)
                let phase = u*1.78 + time*2.8
                c.color(0.85,0.94,0.94,0.28+0.16*cos(phase))
                c.oval(width*(u/31-0.5),0.05+0.12*sin(phase),0.42+0.34*sin(9*u),0.044+0.042*sin(u))
            }
            c.restoreGState()
        }
    }

    private func shelf(_ c: CGContext, _ radius: Double) {
        // A low continuous lip spans the whole channel. Amber arrows point up
        // so it reads differently from the flat turquoise currents.
        c.color(0.04,0.19,0.32,0.66)
        c.oval(0,0.05,radius*1.09,0.34)
        if let barrier = art.barriers[run.level] {
            let wave = run.level == .tempest
            let height = wave ? 1.26 + 0.11*cos(time*6) : 1.07
            c.place(barrier,-radius*1.04,0.04-height,radius*2.08,height)
            for i in 0..<60 {
                let k = Double(i)
                let x = (k/30-1)*radius
                let spray = sin(k*35.4+time*4.3)
                c.color(0.80,0.95,0.99,0.4+0.26*spray)
                c.oval(x,0.02+0.025*spray,0.24+0.13*cos(k*6.5),0.03+0.02*spray)
                if wave { c.oval(x, -height*(1-0.6*abs(x/radius))+spray*0.12,0.1,0.048) }
            }
        } else {
            let slab = art.bergs[0]
            for i in -2...2 {
                let x = Double(i)*radius*0.40
                let height = 0.96 + 0.14*cos(Double(i)*1.35)
                c.saveGState()
                c.translateBy(x:x,y:0.04)
                if !i.isMultiple(of:2) { c.scaleBy(x:-1,y:1) }
                c.place(slab,-radius*0.24,-height,radius*0.48,height)
                c.restoreGState()
            }
        }
        c.setLineJoin(.round)
        for i in -2...2 {
            let x = Double(i)*radius*0.39
            let y = -1.35 + 0.06*sin(time*7)
            for j in 0...1 {
                let top = y - 0.34*Double(j)
                let points = [CGPoint(x:x-0.46,y:top),CGPoint(x:x,y:top-0.32),CGPoint(x:x+0.46,y:top)]
                c.setStrokeColor(red:0,green:0.09,blue:0.17,alpha:0.85)
                c.setLineWidth(0.24)
                c.addLines(between:points)
                c.strokePath()
                c.setStrokeColor(red:1,green:0.72,blue:0.21,alpha:1)
                c.setLineWidth(0.115)
                c.addLines(between:points)
                c.strokePath()
            }
        }
    }

    private func weather(_ c: CGContext) {
        if polar { snowfall(c); return }
        let level = run.level
        if level == .comet && run.zone < 2 {
            c.saveGState()
            c.setLineCap(.round)
            for i in 0..<5 {
                let k = Double(i)
                let phase = time*(0.53+0.07*k)+k*0.711
                let t = (phase-floor(phase))*2.3
                guard t < 1 else { continue }
                let side = i.isMultiple(of:2) ? 1.0 : -1.0
                let x = w*(0.5 + side*(0.59-0.45*t+0.09*sin(k*4)))
                let y = horizon*(t-0.14)
                for j in 0..<12 {
                    let a = Double(j)
                    let alpha = sin(t * .pi) * (1-a/12)
                    let dx = side*h*0.012
                    c.setStrokeColor(red:1,green:0.88-a*0.05,blue:0.44,alpha:alpha)
                    c.setLineWidth(h*(0.006-0.0004*a))
                    c.move(to:CGPoint(x:x+dx*a,y:y-0.006*h*a))
                    c.addLine(to:CGPoint(x:x+dx*(a+1),y:y-0.006*h*(a+1)))
                    c.strokePath()
                }
            }
            c.restoreGState()
        }
        let rain = level == .tempest
        let sparks = level == .caldera || (level == .comet && run.zone == 1)
        let motes = level == .geode || (level == .mangrove && run.zone == 2)
        guard rain || sparks || motes else { return }
        for i in 0..<(rain ? 230 : 90) {
            let k = Double(i)
            let travel = k*21.731 - run.distance - time*1.34
            let z = travel - floor(travel/55)*55
            let base = project(31*sin(k*73.54)+1.2*cos(k+time),z)
            let scale = zoom/(9.6+z)
            let phase = k*7.17 + time*(rain ? -18 : 0.93+0.63*sin(k))
            let y = base.y - (phase - floor(phase/19)*19)*scale
            guard base.x > 0, base.x < w, y > 0, y < h else { continue }
            let alpha = min(1,z/4)*min(1,(55-z)/8)
            if rain {
                c.setStrokeColor(red:0.8,green:0.87,blue:1,alpha:alpha*0.27)
                c.setLineWidth(max(0.55,scale*0.017))
                c.move(to:CGPoint(x:base.x+scale*0.23,y:y-scale*0.83))
                c.addLine(to:CGPoint(x:base.x,y:y))
                c.strokePath()
            } else {
                let r = max(0.7,0.052*scale)
                let glow = alpha*(0.53+0.46*sin(k+time*3))
                let cool = level == .geode
                c.color(cool ? 0.39 : 1,sparks ? 0.38 : 0.97,cool ? 1 : 0.11,glow*0.21)
                c.oval(base.x,y,r*2.6,r*2.6)
                c.color(1,sparks ? 0.67 : 1,cool ? 1 : 0.38,glow)
                c.oval(base.x,y,r,r*(sparks ? 1.6 : 1))
            }
        }
    }

    private func snowfall(_ c: CGContext) {
        // Wrap snow in world space. Close flakes expand from the vanishing
        // point while the far field settles slowly into the fjord.
        let travel = run.distance + time*0.42
        for i in 0..<240 {
            let k = Double(i)
            let z = k*17.253 - travel
            let depth = z - floor(z/58)*58
            let x = 30*sin(k*93.84) + 1.6*sin(time*0.5+k)
            let fall = k*5.747 - time*(0.7+0.4*cos(k))
            let height = fall - floor(fall/22)*22
            let base = project(x,depth)
            let m = zoom/(9.6+depth)
            let y = base.y - height*m
            guard base.x > 0, base.x < w, y > 0, y < h else { continue }
            let r = max(0.48,m*0.038)
            c.color(0.87,0.96,1,min(1,depth/4)*min(1,(58-depth)/8)*(0.45+0.2*sin(k+time)))
            c.oval(base.x,y,r,r*1.21)
        }
    }

    private var skerry: CGImage {
        if polar { return art.bergs[0] }
        switch run.level {
        case .caldera, .comet, .canyon, .geode, .tempest:
            return art.islands[.tempest]!
        default: return art.reef
        }
    }

    private func rock(_ c: CGContext, _ r: Double, _ danger: Bool, _ reverse: Bool) {
        if reverse { c.scaleBy(x:-1,y:1) }
        c.color(0.015,0.09,0.09,0.38)
        c.oval(0,0,r*1.04,r*0.071)
        c.saveGState()
        c.scaleBy(x:1,y:-0.45)
        c.setAlpha(0.26)
        c.place(skerry,-r,-r,2*r,r)
        c.restoreGState()
        c.place(skerry,-r,-r*0.96,2*r,r)
        for n in 0..<46 {
            let u = Double(n)/46
            let surf = sin(u*78 + time*3.8)
            c.color(0.85,0.98,1,0.23 + 0.14*surf)
            c.oval((u-0.5)*2.20*r, (surf*0.011+0.013*sin(u*19))*r,
                   r*(0.042+0.026*cos(u*41)), (0.006+0.005*sin(u*117))*r)
        }
        if danger {
            c.setStrokeColor(red:1,green:0.42,blue:0.16,alpha:0.94)
            c.setLineWidth(0.065)
            c.addLines(between:[CGPoint(x:-0.26,y:-r-0.24),CGPoint(x:0,y:-r),CGPoint(x:0.26,y:-r-0.24)])
            c.strokePath()
        }
    }

    private func amber(_ c: CGContext, _ index: Int) {
        let phase = time*2.5 + Double(index)*0.65
        c.color(1,0.7,0.15,0.55)
        c.oval(0,0,0.26,0.062)
        c.translateBy(x:0,y:-0.89 + sin(phase)*0.09)
        c.scaleBy(x:0.83+cos(phase)*0.22,y:1)
        for n in 1...6 {
            let r = 0.39+Double(n)*0.065
            c.color(1,0.61,0.08,0.07)
            c.oval(0,0,r,r)
        }
        let top = CGPoint(x:0,y:-0.53), left = CGPoint(x:-0.36,y:0), right = CGPoint(x:0.36,y:0)
        let foot = CGPoint(x:0,y:0.53), core = CGPoint(x:sin(phase)*0.18,y:-0.06)
        c.color(1,0.71,0.13,1); c.polygon([top,right,foot,left])
        c.color(1,0.95,0.72,1); c.polygon([top,left,core])
        c.color(0.93,0.36,0.02,1); c.polygon([right,core,foot])
        c.setStrokeColor(red:1,green:0.95,blue:0.7,alpha:1)
        c.setLineWidth(0.038)
        c.addLines(between:[top,left,foot,right,top])
        c.strokePath()
    }

    // Coins have a dark edge, a moving highlight and a diamond stamped into
    // both faces. Each coin is projected from its own course position.
    private static let gold = CGGradient(colorSpace:CGColorSpaceCreateDeviceRGB(),
        colorComponents:[1,0.99,0.71,1, 1,0.79,0.12,1, 0.96,0.39,0.01,1],
        locations:[0,0.42,1], count:3)!

    func coinLift(_ mark: Mark) -> Double {
        // The rider scales with screen height. Cancel the horizontal field of view
        // here so tablet framing and boost zoom preserve the same airborne arc.
        (2.05 + 1.90 * mark.coinHeight) * h / zoom
    }

    private func coin(_ c: CGContext, _ mark: Mark) {
        let phase = quiet ? 0 : time*3.5 + mark.z*0.2
        // The broken reflection anchors the airborne pickup to its spot on the water.
        for k in 0..<6 {
            let i = Double(k)
            c.color(1,0.74,0.13,0.60-i*0.09)
            c.oval(0.12*sin(i+phase),0.16*i,0.46-i*0.06,0.052)
        }
        c.saveGState()
        c.translateBy(x:0,y:-coinLift(mark) - 0.055*sin(phase))
        c.scaleBy(x:0.76,y:0.76)
        for ring in 1...4 {
            let r = 0.54 + Double(ring)*0.14
            c.color(1,0.64,0.07,0.075)
            c.oval(0,0,r,r)
        }
        c.scaleBy(x:0.79+0.19*cos(phase),y:1)
        c.color(0.24,0.09,0.01,0.94)
        c.oval(0,0.055,0.57,0.57)
        c.color(0.92,0.42,0.01,1)
        c.oval(0,0.04,0.53,0.53)
        c.color(1,0.99,0.78,1)
        c.oval(0,-0.035,0.53,0.53)
        c.color(0.72,0.33,0.02,1)
        c.oval(0,0,0.45,0.45)
        c.saveGState()
        c.addEllipse(in:CGRect(x:-0.40,y:-0.40,width:0.8,height:0.8))
        c.clip()
        c.drawLinearGradient(Self.gold,start:CGPoint(x:-0.25,y:-0.40),end:CGPoint(x:0.21,y:0.4),options:[])
        c.restoreGState()
        c.color(0.73,0.26,0.01,1)
        c.polygon([CGPoint(x:0,y:-0.31),CGPoint(x:0.21,y:0),CGPoint(x:0,y:0.31),CGPoint(x:-0.21,y:0)])
        c.color(1,0.87,0.3,1)
        c.polygon([CGPoint(x:0,y:-0.21),CGPoint(x:0.14,y:0),CGPoint(x:0,y:0.21)])
        let gleam = 0.12 + 0.19*pow(max(0,cos(2*phase)),4)
        c.color(1,1,0.92,1)
        c.oval(-0.35,-0.36,gleam*0.83,0.038)
        c.oval(-0.35,-0.36,0.038,gleam)
        c.restoreGState()
    }

    private func current(_ c: CGContext, gold: Bool = false) {
        for n in 0..<3 {
            let y = Double(n)*0.36 - 0.78
            if gold { c.color(1,0.64,0.05,0.72) } else { c.color(0.10,0.93,0.90,0.46) }
            c.polygon([CGPoint(x:-2.25,y:y+0.43),CGPoint(x:0,y:y-0.2),CGPoint(x:2.25,y:y+0.43),
                       CGPoint(x:2.25,y:y+0.78),CGPoint(x:0,y:y+0.21),CGPoint(x:-2.25,y:y+0.78)])
            c.setStrokeColor(red:0.79,green:1,blue:0.95,alpha:0.92)
            c.setLineWidth(0.103)
            c.addLines(between:[CGPoint(x:-2.25,y:y+0.53),CGPoint(x:0,y:y),CGPoint(x:2.25,y:y+0.53)])
            c.strokePath()
        }
    }

    // Articulated gliders bank across the channel on different orbits. Each outer
    // wing joint trails its elbow. Local height is projected against camera depth.
    private func flight(_ c: CGContext) {
        guard !title else { return }
        for i in 0..<3 {
            let n = Double(i)
            let phase = time*0.38 + n*0.16
            let depth = 25 + 14*cos(phase) + n*7
            let lateral = 27*sin(phase) + n*2
            let a = project(lateral,depth)
            let scale = zoom/(depth+9.6)
            let height = (11 + 3*sin(phase*1.8+n) + n*2)*scale
            guard a.x > -scale*4, a.x < w+scale*4, a.y-height > -scale*2 else { continue }
            let beat = sin(time*5.6+n*3)*max(0,sin(phase*3))
            c.saveGState()
            c.translateBy(x:a.x,y:a.y-height)
            c.rotate(by:0.23*sin(phase*2.1))
            c.scaleBy(x:scale,y:scale)
            c.color(0.06,0.09,0.098,0.81)
            let beak = cos(phase)*0.73
            c.polygon([CGPoint(x:beak,y:-0.21),CGPoint(x:-beak*0.46,y:-0.39),
                       CGPoint(x:-0.14,y:0.06),CGPoint(x:0,y:0.39),CGPoint(x:0.15,y:0.09)])
            for side in [-1.0,1.0] {
                let wrist = CGPoint(x:side*1.3,y:-0.44-beat*0.67)
                let tip = CGPoint(x:side*3.0,y:0.1-beat*1.6+sin(time*5.6+n*3-1.0)*0.13)
                c.beginPath()
                c.move(to:CGPoint(x:0,y:0.04))
                c.addLine(to:wrist)
                c.addQuadCurve(to:tip,control:CGPoint(x:side*2.26,y:wrist.y-0.1))
                c.addQuadCurve(to:CGPoint(x:0,y:0.28),control:CGPoint(x:side*1.24,y:wrist.y+0.12))
                c.closePath()
                c.fillPath()
            }
            c.restoreGState()
        }
    }

    private func drift(_ c: CGContext) {
        // Travelling wavelets supply optic flow even when a user reduces camera motion.
        let travel = run.distance + time*0.65
        for i in 0..<210 {
            let k = Double(i)
            let z = (k*13.38-travel).truncatingRemainder(dividingBy:78)
            let depth = z < -2.4 ? z+78 : z
            let p = project(sin(k*58.312)*24,depth)
            guard p.x >= 0, p.x < w else { continue }
            let r = zoom/(9.6+depth)
            c.color(0.76,0.94,0.99,0.13+0.08*sin(time*3+k))
            c.oval(p.x,p.y,r*(0.07+abs(sin(k))*0.19),0.016*r)
        }
        if !polar && (run.zone == 0 || run.zone == 2) {
            for i in 0..<48 {
                let k = Double(i)
                let u = (k*0.381+time*0.009).truncatingRemainder(dividingBy:1)
                let y = (k*0.117+time*0.015).truncatingRemainder(dividingBy:1)
                let radius = h*(0.002 + 0.0015*sin(k))
                c.color(1,0.78,0.34,0.28+0.26*sin(time*2+k))
                c.oval(u*w,(0.96-y)*h,radius,radius)
            }
        }
    }

    var finishTint: (Double,Double,Double) {
        let shades: [(Double,Double,Double)] = [(0.14,0.96,0.74),(1,0.51,0.24),(0.19,0.68,1),(1,0.79,0.19)]
        return run.board == .classic && boardTier > 0 ? shades[boardTier-1] : boardTint
    }

    // Coordinates are in the neutral rider texture's 450-unit design space.
    func board(_ c: CGContext, _ size: Double) {
        c.place(art.rider,-size*0.5,-size,size,size)
        guard boardTier > 0 || run.board != .classic else { return }
        let (r,g,b) = finishTint
        c.saveGState()
        c.scaleBy(x:size/450,y:size/450)
        c.translateBy(x:-225,y:-450)
        c.setLineCap(.round)
        c.setLineJoin(.round)
        for underlay in [true,false] {
            if underlay {
                c.setLineWidth(16)
                c.setStrokeColor(red:0.09,green:0.05,blue:0.025,alpha:0.88)
            } else {
                c.setLineWidth(9)
                c.setStrokeColor(red:r,green:g,blue:b,alpha:0.98)
            }
            c.move(to:CGPoint(x:161,y:359))
            c.addQuadCurve(to:CGPoint(x:177,y:433),control:CGPoint(x:141,y:404))
            c.addQuadCurve(to:CGPoint(x:269,y:433),control:CGPoint(x:225,y:452))
            c.addCurve(to:CGPoint(x:278,y:278),control1:CGPoint(x:314,y:406),control2:CGPoint(x:316,y:329))
            c.strokePath()
        }
        c.color(r,g,b,1)
        c.oval(225,403,9,8)
        for index in 0..<boardTier {
            let u = Double(index)
            let x = 246 - 3*u, y = 303 + 14*u
            c.polygon([CGPoint(x:x-14,y:y+5),CGPoint(x:x,y:y-4),CGPoint(x:x+14,y:y+5),
                       CGPoint(x:x,y:y+2)])
        }
        if boardTier >= 2 {
            for side in [-1.0,1.0] {
                c.polygon([CGPoint(x:225+side*14,y:405),CGPoint(x:225+side*55,y:382),
                           CGPoint(x:225+side*39,y:414),CGPoint(x:225+side*39,y:397)])
            }
        }
        if boardTier >= 3 {
            c.color(1,0.97,0.78,0.97)
            c.polygon([CGPoint(x:225,y:382),CGPoint(x:230,y:404),CGPoint(x:225,y:429),CGPoint(x:220,y:404)])
        }
        if run.board != .classic { insignia(c) }
        if boardTier == 4 {
            for i in 0..<7 {
                let x = 225 + 12*Double(i-3)
                c.oval(x,438-abs(x-225)*0.09,3,3)
            }
        }
        c.restoreGState()
    }

    private func surfer(_ c: CGContext) {
        let takeoff = title ? 1 : max(0,1-run.time*1.7)
        let size = h*(0.245 + takeoff*0.202 + 0.028*tension)
        let sx = project(run.x,0).x
        let base = tail + wakeOffset
        let sy = base - run.altitude*jumpScale
        if !title && run.crash != nil {
            wipeout(c,sx,base,size)
            return
        }
        c.color(0.014,0.09,0.1,0.42)
        c.oval(sx,base-size*0.045,size*0.26,size*0.061)
        if run.altitude < 0.12 {
            c.saveGState()
            c.translateBy(x:sx,y:base)
            c.scaleBy(x:1,y:-0.55)
            c.setAlpha(0.25)
            ridingPose(c,size)
            c.restoreGState()
        }
        if tension > 0 {
            for side in [-1.0,1.0] {
                let anchor = CGPoint(x:sx+side*min(h*0.315,w*0.142),y:h*0.568)
                let tie = CGPoint(x:sx+side*size*0.11,y:sy-size*0.09)
                c.setLineCap(.round)
                for width in [0.012,0.005] {
                    c.setStrokeColor(red:width>0.01 ? 0.26 : 0.98,green:width>0.01 ? 0.13 : 0.69,blue:0.20,alpha:0.92)
                    c.setLineWidth(h*width)
                    c.addLines(between:[anchor,tie])
                    c.strokePath()
                }
                c.color(0.26,0.14,0.07,1)
                c.oval(anchor.x,anchor.y,h*0.016,h*0.016)
            }
        }
        if run.altitude < 0.32 { foam(c,sx,base,size) }
        if run.board != .classic { boardTrail(c,sx,base,size) }
        if run.burstTime > 0 || run.perfectFlash > 0 || run.shortcutFlash > 0 { burst(c, sx, base, size) }
        c.saveGState()
        c.translateBy(x:sx,y:sy)
        ridingPose(c,size)
        c.restoreGState()
        if !quiet && run.coinFlash > 0.48 {
            let progress = (1-run.coinFlash)/0.52
            for i in 0..<(6+run.lastCoins*2) {
                let a = Double(i)*2.4
                let r = size*(0.15+progress*(0.55+0.18*cos(13*a)))
                let px = sx+cos(a)*r, py = sy-size*0.6+sin(a)*r-size*progress*0.31
                let ray = (1-progress)*size*0.043
                c.color(1,0.77+0.19*cos(a),0.22,1-progress)
                c.oval(px,py,ray,ray*0.32)
                c.oval(px,py,ray*0.32,ray)
            }
        }
        if run.glint > 0 {
            for i in 0..<14 {
                let k = Double(i)*2.4, r = size*(0.28-run.glint)*2
                c.color(1,0.82,0.29,run.glint*3.5)
                c.oval(sx+sin(k)*r,sy-size*0.42+cos(k)*r,h*0.004,h*0.004)
            }
        }
    }

    private func foam(_ c: CGContext, _ sx: Double, _ sy: Double, _ size: Double) {
        let force = title ? 0.43 : 0.48 + run.speed*0.014 + run.splash
        let drift = time*0.7 + run.distance*0.054
        for i in 0..<330 {
            let k = Double(i)
            let side = i%2 == 0 ? 1.0 : -1.0
            let age = (k*0.618+drift).truncatingRemainder(dividingBy:1)
            let jitter = sin(k*333.119)
            let outside = max(0,-side*run.carve)
            let span = age*size*force*(1+0.65*outside)
            let x = sx + side*(size*0.122+span*(0.88+jitter*0.49)) - age*run.lateral*h*0.012
            let curve = 0.9*age - (0.25+0.11*cos(k*82))*sin(age*Double.pi)
            let spray = outside*(0.18+0.23*cos(k*11))*sin(age*Double.pi)
            let y = sy + size*(force*curve - 0.065 + 0.035*jitter - spray)
            let r = size*(0.005 + (1-age)*0.015*(1+cos(k*33)))
            c.color(0.69,0.94,0.97,0.21*(1-age))
            c.oval(x,y,2.2*r,r)
            c.color(0.96,1,1,0.82*(1-age))
            c.oval(x+jitter*r,y-r,r*0.57,r*0.38)
        }
    }
}

// The sea, flags, wildlife and pickups all use the board's camera. Their
// positions advance with the crossing, even when the rider changes speed.
private extension Camera {
    func gate(_ c: CGContext, _ turn: Fork) {
        let alpha = min(1, (90 - (turn.entrance-run.distance))/48)
        for z in [turn.exit, turn.rockZ + 6, turn.rockZ - 7, turn.entrance] {
            let ahead = z-run.distance
            guard ahead > -1 else { continue }
            let unit = zoom/(9.6+ahead)
            for side in [-1.0,1.0] {
                let p = project(turn.goldX+side*Fork.radius, ahead)
                c.saveGState()
                c.setAlpha(alpha*min(1, ahead+1))
                c.translateBy(x:p.x,y:p.y)
                c.scaleBy(x:unit*side,y:unit)
                let phase = z + time*3.6 + side*2
                c.color(1,0.54,0.02,0.42)
                for i in 0..<5 {
                    let l = Double(i)
                    c.oval(sin(l+phase)*0.08,l*0.12,0.26-l*0.039,0.044)
                }
                c.translateBy(x:0,y:0.045*sin(phase))
                c.rotate(by:0.085*sin(phase+1))
                c.color(0.19,0.088,0.025,1)
                c.oval(0,0,0.32,0.14)
                c.fill(CGRect(x:-0.049,y:-1.77,width:0.098,height:1.68))
                c.color(1,0.57,0.03,1)
                c.oval(0,-0.19,0.28,0.23)
                c.polygon([CGPoint(x:0,y:-1.73),CGPoint(x:0.79,y:-1.44+0.09*sin(phase*2)),
                           CGPoint(x:0,y:-1.12)])
                c.color(1,0.97,0.74,1)
                c.oval(0,-0.23,0.27,0.069)
                c.oval(0,-1.75,0.072,0.072)
                c.restoreGState()
            }
            if z == turn.exit {
                let p = project(turn.goldX,ahead)
                c.saveGState()
                c.translateBy(x:p.x,y:p.y)
                c.scaleBy(x:unit,y:unit)
                c.setAlpha(alpha)
                current(c,gold:true)
                c.restoreGState()
            }
        }
    }

    func depth(of wave: Wake) -> Double {
        wave.depth(at:run.distance)
    }

    func giant(_ c: CGContext, _ wave: Wake) {
        let depth = depth(of:wave)
        let side = wave.direction
        let p = project(wave.center(at:run.distance),depth)
        let unit = zoom/(9.6+depth)
        let creature = art.giants[wave.species]
        let length = wave.length
        let height = length * Double(creature.height)/Double(creature.width)
        // Rise from the water, then settle at the precise silhouette used by
        // the collision check. A close pass carries the animal behind the rider.
        let t = min(1,max(0,(wave.crossing-run.distance)/96))
        let dive = max(0,(t-0.56)/0.44)
        let lift = wave.waterline*length/1254 + height*(0.19*sin(.pi*t)-0.84*dive*dive+0.046*sin(28*t))
        let pitch = -0.12*sin(.pi*t) + 0.045*sin(t*29)
        guard lift > -0.3 else { return }
        c.saveGState()
        c.translateBy(x:p.x,y:p.y)
        c.scaleBy(x:side*unit,y:hazardVerticalScale(depth:depth))
        c.setAlpha(min(1,max(0,(lift+0.3)/1.2))*min(1,(depth+2.56)/1.65))
        let shadow = max(0, min(1,lift/4))
        c.color(0.025,0.09,0.1,0.63*shadow)
        c.oval(-2,0,length*0.49,0.45)
        // Broken reflections follow the changing angle of the animal's back.
        for k in 0..<9 {
            let n = Double(k)
            c.saveGState()
            c.clip(to:CGRect(x:-length*0.6,y:n*0.28,width:length*1.2,height:0.26))
            c.translateBy(x:sin(n*4+time*3)*0.59,y:0)
            c.scaleBy(x:1,y:-0.37)
            c.rotate(by:pitch)
            c.setAlpha(shadow*(0.35-0.037*n))
            c.place(creature,-length/2,-lift,length,height)
            c.restoreGState()
        }
        c.saveGState()
        c.beginPath()
        c.move(to:CGPoint(x:-23,y:-18))
        for i in -46...46 {
            let x = Double(i)*0.5
            let surf = sin(x*1.36+time*3.7)*0.086 + 0.07*cos(x*3.32-time*2.4)
            c.addLine(to:CGPoint(x:x,y:surf))
        }
        c.addLine(to:CGPoint(x:23,y:-18))
        c.closePath()
        c.clip()
        c.rotate(by:pitch)
        c.place(creature,-length/2,-lift,length,height)
        c.restoreGState()
        // Draw the bow wave and ballistic spray in metres, sliding back
        // along the flanks as droplets return to the surface.
        for i in 0..<250 {
            let n = Double(i)
            let u = n/250
            let age = (time*1.48+n*0.618).truncatingRemainder(dividingBy:1)
            let cross = (u-0.5)*length
            let offset = cross - 0.95*age
            let height = 0.09 + abs(sin(n*7.278)) * (0.32+pow(abs(2*u-1),3)*0.56)
            let y = 4*age*(1-age)*height
            let radius = 0.05+0.065*cos(n*12.5)*cos(n*12.5)
            c.color(0.78,0.94,0.98,0.43+0.27*sin(n))
            c.oval(offset,0.46*sin(n*47+time*3.7),radius*5,radius*1.2)
            c.color(0.97,1,1,(1-age)*0.84)
            c.oval(offset,-y,radius*1.45,radius)
        }
        c.restoreGState()
    }

    func burst(_ c: CGContext, _ x: Double, _ y: Double, _ size: Double) {
        let gold = run.shortcutFlash > 0
        let life = min(1, max(run.burstTime,run.perfectFlash,run.shortcutFlash))
        let age = 1-life
        c.saveGState()
        c.setStrokeColor(red:gold ? 1 : 0.55,green:gold ? 0.78 : 1,blue:gold ? 0.2 : 0.98,alpha:life*0.75)
        c.setLineWidth(size*0.026)
        let r = (0.30 + 1.75*age)*size
        c.strokeEllipse(in:CGRect(x:x-r,y:y-r*0.25,width:r*2,height:r*0.5))
        for i in 0..<76 {
            let n = Double(i)
            let t = (time*2.2 + n*0.618).truncatingRemainder(dividingBy:1)
            let side = i.isMultiple(of:2) ? 1.0 : -1.0
            let px = x+side*size*(0.17+t*(0.55+0.46*abs(sin(n))))
            let py = y+size*(t*0.57-sin(t*Double.pi)*(0.12+0.68*abs(cos(n*2.6))))
            c.color(gold ? 1 : 0.54, gold ? 0.77 : 1, gold ? 0.19 : 1, life*(1-t))
            c.oval(px,py,size*0.036,size*0.012)
        }
        c.restoreGState()
    }
}
