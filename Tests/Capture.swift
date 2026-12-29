import SwiftUI
import ImageIO
import UniformTypeIdentifiers

@main
enum Capture {
    @MainActor static func main() throws {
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
        s.ride.distance = 94
        s.ride.x = 0
        s.ride.passed = Voyage.course.prefix(while:{$0.z<=94}).count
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
    }
}
