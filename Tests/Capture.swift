import SwiftUI
import ImageIO
import UniformTypeIdentifiers

@main
enum Capture {
    @MainActor static func main() throws {
        precondition(Seascape.ocean != nil, "Capture the same Metal ocean used for gameplay")
        let suite = "Tidefall.Frames.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        let s = Session(store:defaults, audible:false)
        let output = URL(fileURLWithPath: CommandLine.arguments[1],isDirectory:true)
        func frame(_ name:String, _ w:Double = 844, _ h:Double = 390, _ scale:Double = 1.5) {
            let view = TidefallView(game:s).frame(width:w,height:h)
            let renderer = ImageRenderer(content:view)
            renderer.scale = scale
            let url = output.appendingPathComponent(name+".jpg")
            let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
            CGImageDestinationAddImage(dest,renderer.cgImage!,[kCGImageDestinationLossyCompressionQuality:0.91] as CFDictionary)
            precondition(CGImageDestinationFinalize(dest))
            print(name)
        }
        frame("Harbor")
        frame("Tablet",1024,768,1)
        s.show(.guide)
        frame("Guide",568,320)
        s.back()
        s.beginDraw()
        s.tension = 0.97
        frame("Sling")
        s.release()
        s.clock = 1.8
        s.ride.distance = 72
        s.ride.passed = Voyage.course.prefix(while:{$0.z<=72}).count
        s.ride.vertical = 0
        s.ride.time = 2
        frame("Steering",720,360)
        s.ride.time = 6
        s.ride.x = -2
        s.ride.boost = 0
        frame("Run")
        s.ride.x = -Voyage.width
        frame("LeftEdge",568,320)
        s.ride.distance = 125
        s.ride.x = 0
        s.ride.passed = Voyage.course.prefix(while:{$0.z<=125}).count
        precondition(s.ride.jumpWindow)
        frame("Reef",720,360)
        s.ride.x = -2
        s.ride.distance = 542
        s.ride.passed = Voyage.course.prefix(while:{$0.z<=542}).count
        s.ride.altitude = 1.35
        frame("Thunder",1024,768,1)
        s.ride.altitude = 0
        s.ride.distance = 1351
        s.ride.passed = Voyage.course.prefix(while:{$0.z<=1351}).count
        frame("Ember")
        s.pause()
        frame("Pause")
        s.bankRun()
        frame("Result")
        s.show(.outfitter)
        frame("Shop",568,320)
        s.back()
        s.harbor()
        s.accessibleLaunch()
        s.ride.distance = Voyage.goal
        s.ride.passed = s.ride.marks.count
        s.bankRun()
        frame("NextLevel",720,360)
        s.continueRide()
        precondition(s.ride.level == .ice && s.screen == .harbor)
        frame("IceHarbor")
        frame("IceTablet",1024,768,1)
        frame("IceMini",568,320)
        s.show(.guide)
        frame("IceGuide",568,320)
        s.back()
        s.accessibleLaunch()
        s.ride.vertical = 0
        s.ride.boost = 0
        func position(_ z: Double, _ x: Double) {
            s.ride.distance = z
            s.ride.x = x
            s.ride.passed = s.ride.marks.prefix(while:{$0.z<=z}).count
            s.ride.time = z / s.ride.speed
            s.clock = s.ride.time
        }
        position(123,4)
        frame("IceFork",568,320)
        position(335,2)
        frame("Mosasaur",1024,768,1)
        let firstAnimal = s.ride.wakes[0]
        position(firstAnimal.crossing-1,firstAnimal.from)
        frame("NearFin")
        position(firstAnimal.crossing-0.1,firstAnimal.tail-0.6)
        s.ride.altitude = 2.4
        frame("FinTablet",1024,768,1)
        s.ride.altitude = 0
        s.ride.wakeMetres = 28
        position(366,2.5)
        frame("IceWake")
        s.ride.wakeMetres = 0
        position(72,2)
        frame("Fjord")
        position(245,-4)
        precondition(s.ride.shelfAhead)
        frame("Shelf")
        frame("NarrowShelf",568,320)
        let before = s.ride
        s.ride.speed = 38
        position(294,0)
        s.ride.clearance = 0.15
        s.ride.clearedShelf = true
        s.ride.lastCoins = 5
        s.ride.coinFlash = 0.10
        precondition(s.ride.coinCue(gear:s.book) == .jumpLeft)
        frame("AfterShelf")
        s.ride = before
        position(627,2)
        frame("Vault")
        position(1183,4)
        frame("Aurora")
        position(1300,0)
        frame("Sound")
        s.ride.shelvesCleared = 3
        s.ride.airCoins = 48
        s.ride.shortcuts = 2
        s.ride.wakeMetres = 96
        s.ride.perfectLandings = 3
        s.ride.earned += s.ride.shortcutAmber + s.ride.coinAmber + s.ride.wakeAmber + 3*Voyage.shelfBonus
        position(Voyage.goal,0)
        s.bankRun()
        frame("IceResult",568,320)
        s.harbor()
        frame("IceRecord",568,320)

        // Play a real launch through the first trail, then spend its reward.
        s.select(.coast)
        var now = 500.0
        s.advance(to:now)
        s.accessibleLaunch()
        func run(to z: Double) {
            while s.ride.distance < z && s.screen == .riding {
                now += 1/60
                s.advance(to:now)
            }
            precondition(s.screen == .riding)
        }
        run(to:56)
        precondition(s.ride.coinCue(gear:s.book) == .jump)
        frame("Coins")
        frame("CoinsTablet",1024,768,1)
        frame("CoinsMini",568,320)
        s.leap()
        run(to:66)
        precondition(s.ride.airCoins == 1)
        frame("Leap")
        run(to:73)
        precondition(s.ride.airCoins == 3)
        frame("Apex")
        run(to:82)
        precondition(s.ride.airCoins == 5)
        frame("Collected")
        let coast = s.ride
        run(to:94)
        s.ride.coinFlash = 0
        position(114,-3.8)
        frame("Fork")
        position(121,-4.75)
        precondition(s.ride.shortcutJump)
        frame("Shortcut")
        position(309,-2)
        frame("Approach")
        position(309,0)
        precondition(s.ride.jumpWindow && s.ride.animalWarning?.direction == 1)
        frame("ReefAndAnimal",568,320)
        position(338,-5)
        frame("Elasmosaur")
        position(350,-5)
        frame("NearTail")
        s.ride.wakeMetres = 23
        position(361,-4)
        frame("Wake")
        s.ride.wakeMetres = 43
        position(381,-1)
        frame("Dive")
        s.ride = coast
        s.pause()
        s.bankRun()
        frame("CoinResult",568,320)
        s.show(.outfitter)
        s.buy(.springs)
        s.buy(.springs)
        s.buy(.magnet)
        s.buy(.guardRails)
        frame("Gear")
        frame("GearTablet",1024,768,1)
        for page in 1...2 {
            s.selectGearPage(page)
            frame("GearPage\(page)",568,320)
            frame("GearPageTablet\(page)",1024,768,1)
        }
        s.back()
        s.harbor()
        for level in Level.allCases.dropFirst(2) {
            s.select(level)
            let n = level.rawValue
            s.book.rig = (0..<18).map { min(4,max(0,[0,1,8,20,40,60,70,72][n-3]-4*$0)) }
            frame("Harbor\(n)",568,320)
            s.accessibleLaunch()
            s.ride.vertical = 0
            s.ride.boost = 0
            for (index,distance) in [93.0,626,1183].enumerated() {
                position(distance,0)
                frame("Level\(n)-\(index+1)")
            }
            position(244,level.world.lanes[3])
            frame("Jump\(n)")
            position(Voyage.goal,0)
            s.bankRun()
            if level == .comet {
                frame("FinalResult",568,320)
                s.show(.outfitter)
                frame("MaxGear",568,320)
                s.back()
            }
            s.harbor()
        }
        s.select(.coast)
        s.book = Journal()
        for cause in [Crash.reef,.animal,.barrier] {
            if cause == .barrier { s.select(.ice) }
            s.accessibleLaunch()
            var warning = false
            while s.screen == .riding && now < 800 {
                if cause != .reef {
                    let v = s.ride
                    let next = v.marks[v.passed...].first { $0.kind == .current }
                    s.steer(v.distance >= 290 ? 3.5 : (next?.x ?? v.x))
                    if v.distance >= 330 && !warning {
                        precondition(v.animalWarning != nil)
                        frame("AnimalWarning")
                        warning = true
                    }
                }
                now += 1/60
                s.advance(to:now)
            }
            precondition(s.screen == .logbook && s.ride.crash == cause)
            frame(cause == .reef ? "ReefCrash" : cause == .animal ? "AnimalCrash" : "BarrierCrash",568,320)
            s.continueRide()
        }
    }
}
