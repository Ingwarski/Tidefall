import SwiftUI

@main
enum MotionChecks {
    static let width = 640, height = 360

    @MainActor static func frame(_ distance: Double, _ level: Level) -> [UInt8] {
        var ride = Voyage(level:level)
        ride.time = 8
        ride.distance = distance
        ride.speed = 25
        ride.passed = ride.marks.count // Hide pickups, reefs and other course markers.
        let view = Seascape(ride: ride, clock: 8, title: false, tension: 0, still: false)
            .frame(width: CGFloat(width), height: CGFloat(height))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let image = renderer.cgImage!
        let bitmap = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                               bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                               bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        bitmap.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return withExtendedLifetime(bitmap) {
            let pixels = bitmap.data!.assumingMemoryBound(to: UInt8.self)
            return Array(UnsafeBufferPointer(start: pixels, count: width * height))
        }
    }

    // Track textured patches by their best local match. Ignore subtle brightness
    // changes and patches that match about as well without moving.
    static func matches(_ a: [UInt8], _ b: [UInt8], side: Int, water: Bool) -> (forward: Int, reverse: Int) {
        var forward = 0, reverse = 0
        let rows = water ? 246...314 : 62...170
        for y in stride(from: rows.lowerBound, through: rows.upperBound, by: 16) {
            for x in stride(from: 50, through: 210, by: 20) {
                let origin = y * width + (side < 0 ? x : width - x)
                func error(_ shift: Int) -> Int {
                    var sum = 0
                    for row in -3...3 {
                        let start = origin + row * 2 * width
                        for col in -3...3 {
                            let i = start + col * 2
                            sum += abs(Int(a[i]) - Int(b[i + shift]))
                        }
                    }
                    return sum
                }
                let stationary = error(0)
                guard stationary > 49 * 3 else { continue }
                var best = stationary, direction = 0
                for dy in -14...14 {
                    for dx in -26...26 {
                        let score = error(dy * width + dx)
                        if score < best {
                            best = score
                            direction = water ? dy : dx * side
                        }
                    }
                }
                guard best * 4 < stationary * 3 else { continue }
                if direction > 0 { forward += 1 }
                if direction < 0 { reverse += 1 }
            }
        }
        return (forward, reverse)
    }

    // Follow the board from release through the first boost and jump. A camera
    // sliding sideways can look like steering even when the physics stay straight.
    static func checkCenter(_ level: Level) {
        var ride = Voyage(level: level)
        ride.speed = 29
        for t in [0.0, 0.3, 0.85, 2.0, 2.4, 4.0] {
            ride.time = t
            ride.distance = ride.speed * t
            ride.altitude = t == 2.4 ? 1.4 : 0
            for (w,h) in [(844.0,390.0), (1024,768), (768,1024), (1280,720)] {
                let camera = Camera(run: ride, time: t, title: false, tension: 0, quiet: false, w: w, h: h)
                precondition(abs(camera.hazardVerticalScale(depth:0)-camera.jumpScale) < 1e-8)
                precondition(abs(camera.hazardVerticalScale(depth:18)-camera.zoom/27.6) < 1e-8)
                for block in ride.strikes {
                    let face = (2*block.bodyRadius-DisasterStrike.draft)*camera.hazardVerticalScale(depth:0)
                    precondition(face > 2.55*camera.jumpScale,"The hazard must rise above the best jump even in portrait")
                }
                precondition(camera.frame.movement.y == 0, "Water must follow the center line")
                for z in [0.0, 4, 16, 60, 170] {
                    precondition(camera.project(0, z).x == w / 2, "Straight ride projected off center")
                }
            }
        }
    }

    static func checkCoinLift(_ level: Level) {
        var ride = Voyage(level: level)
        ride.distance = 56 // First jump prompt, before takeoff.
        let trail = ride.marks.filter { $0.kind == .coin }.prefix(Voyage.coinHeights.count)
        precondition(trail.count == Voyage.coinHeights.count)
        var reference: [Double]?
        for (w, h) in [(844.0, 390.0), (1024, 768)] {
            for boost in [0.0, 1.0] {
                ride.boost = boost
                let camera = Camera(run: ride, time: 2, title: false, tension: 0, quiet: false, w: w, h: h)
                let heights = trail.map { mark -> Double in
                    let z = mark.z - ride.distance
                    let point = camera.project(mark.x, z)
                    precondition(point.x == w / 2, "First trail must stay centered")
                    return (point.y - camera.coinLift(mark) * camera.zoom / (9.6 + z)) / h
                }
                precondition(heights.allSatisfy { $0 < 0.55 }, "Jump coins should clear the rider's head")
                precondition(heights[heights.count / 2] < heights[0], "Jump trail should rise to its crest")
                if let reference {
                    precondition(zip(heights, reference).allSatisfy { abs($0 - $1) < 0.001 },
                                 "Aspect ratio and boost must preserve coin height")
                } else {
                    reference = heights
                }
            }
        }
    }

    @MainActor static func main() {
        setbuf(stdout,nil)
        precondition(Seascape.ocean != nil, "Motion checks require the Metal ocean pipeline")
        for level in Level.allCases {
            var night = Voyage(level:level)
            night.night = true
            night.distance = 1190
            _ = night.peril.update(level:level,distance:night.distance,speed:35,dt:1.0/120)
            let nightView = Camera(run:night,time:25,title:false,tension:0,quiet:false,w:768,h:1024)
            let atmosphere = nightView.frame.atmosphere
            precondition(atmosphere.x == 1 && atmosphere.y == 1)
            precondition(atmosphere.z == Float(Peril.disaster(on:level).rawValue))
            precondition(Set(night.wakes.map(\.species)) == [0,1,2])
            precondition(nightView.project(0,0).x == 384)
            precondition(Seascape.ocean!.snapshot(nightView.frame,width:384,height:512) != nil)
            for variant in CourseLayout.variants {
                let rank = variant.isMultiple(of:2) ? 0 : 4
                var book = Journal()
                book.rig[Gear.trimmer.rawValue] = rank
                book.rig[Gear.foil.rawValue] = rank
                var ride = Voyage(level:level)
                ride.launch(1,gear:book,variant:variant)
                ride.distance = 111
                var scene = Camera(run:ride,time:8,title:false,tension:0,quiet:false,w:844,h:390)
                precondition(scene.frame.fork.w == Float(ride.forks[0].goldX))
                precondition(scene.frame.lanes.x == Float(ride.currentRadius))
                precondition(scene.frame.lanes.y == Float(Fork.radius))
                ride.distance = 350
                scene = Camera(run:ride,time:8,title:false,tension:0,quiet:false,w:844,h:390)
                precondition(scene.frame.wake.w == Float(ride.wakeWidth))
                let animal = ride.wakes[0]
                precondition(scene.frame.encounter.x == Float(animal.crossing))
                precondition(scene.frame.encounter.y == Float(animal.tail))
                precondition(scene.frame.encounter.z == Float(animal.direction))
                precondition(scene.frame.encounter.w == Float(Wake.boardRadius))
                for wave in ride.wakes {
                    for offset in [-75.0,-30,-16,-4,0,4] {
                        let z = wave.crossing+offset
                        let center = wave.x(at:z)
                        precondition(!wave.obscuresWake(x:center,at:z))
                        if offset < 0 {
                            let reef = ride.marks.last { $0.kind == .reef && $0.z < wave.crossing }!
                            precondition(wave.depth(at:z) > reef.z-z)
                        }
                    }
                }
            }
            checkCenter(level)
            checkCoinLift(level)
            for distance in [72.0, 627, 1183] {
                let a = frame(distance,level)
                precondition(a == frame(distance,level), "Repeated render changed while motion was frozen")
                let water = frame(distance + 0.55,level)
                let shore = frame(distance + 6,level)
                for side in [-1, 1] {
                    let waves = matches(a, water, side: side, water: true)
                    let coast = matches(a, shore, side: side, water: false)
                    print(level.title, "metres", distance, "side", side, "downward water", waves, "outward shore", coast)
                    precondition(waves.forward >= 6 && waves.forward > waves.reverse * 2, "Water should flow down past the rider")
                    precondition(coast.forward >= 3 && coast.forward > coast.reverse, "Shore should move away from the centre")
                }
            }
        }
        print("PASS centered camera, raised coin trails, repeatable render, downward water flow and outward shore motion on both sides")
    }
}
