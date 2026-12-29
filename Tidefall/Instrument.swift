import AVFoundation
import Foundation

/// A small playable instrument. No files, audio callbacks or background clocks.
/// All game events and graph changes stay on the main actor. AVAudioEngine
/// receives only immutable, precomputed bodies of sound.
@MainActor
final class Instrument {
    private let engine = AVAudioEngine()
    private lazy var strings = AVAudioMixerNode()
    private lazy var air = AVAudioMixerNode()
    private lazy var wind = AVAudioPlayerNode()
    private lazy var bow = AVAudioPlayerNode()
    private lazy var notes = (0..<10).map { _ in AVAudioPlayerNode() }
    private lazy var hits = (0..<5).map { _ in AVAudioPlayerNode() }
    private var keys = [AVAudioPCMBuffer]()
    private var impacts = [AVAudioPCMBuffer]()
    private var noteIndex = 0, hitIndex = 0
    private var wakeAt = 0.0, nextBeat = 0.0
    private var beat = 0, region = 0, chain = 0, pickup = 0
    private var lastScreen: Screen?
    private var music = false, effects = false, arrived = false

    private func wire() {
        let mono = AVAudioFormat(standardFormatWithSampleRate: Resonance.rate, channels: 1)!
        engine.attach(strings)
        engine.attach(air)
        engine.connect(strings, to: engine.mainMixerNode, format: nil)
        engine.connect(air, to: engine.mainMixerNode, format: nil)
        for node in notes + hits + [wind, bow] {
            engine.attach(node)
            engine.connect(node, to: notes.contains(node) ? strings : air, format: mono)
        }
        keys = Resonance.frequencies.map { Resonance.key($0) }
        impacts = Resonance.Sound.allCases.map { Resonance.effect($0) }
        wind.volume = 0
        bow.volume = 0
    }

    private func start(at now: Double) -> Bool {
        if engine.isRunning { return true }
        guard now >= wakeAt else { return false }
        wakeAt = now + 2
        // Some headless environments lack the system mixer component.
        // AVAudioMixerNode.init raises an Objective-C exception in that case.
        var mixer = AudioComponentDescription(componentType: kAudioUnitType_Mixer,
            componentSubType: kAudioUnitSubType_MultiChannelMixer,
            componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0)
        guard AudioComponentFindNext(nil, &mixer) != nil else { return false }
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.ambient)
            try session.setActive(true)
        } catch { return false }
        #endif
        let device = engine.outputNode.outputFormat(forBus: 0)
        guard device.sampleRate > 0, device.channelCount > 0 else { return false }
        if keys.isEmpty { wire() }
        // A route change can stop the engine while player queues still exist.
        for player in notes + hits + [wind, bow] { player.stop() }
        do { try engine.start() } catch { return false }
        for (node, sound) in [(wind, Resonance.Sound.wind), (bow, .tension)] {
            node.scheduleBuffer(impacts[sound.rawValue], at: nil, options: .loops)
            node.play()
        }
        nextBeat = now
        wakeAt = 0
        return true
    }

    func stop() {
        if !keys.isEmpty {
            for node in notes + hits + [wind, bow] { node.stop() }
            engine.stop()
        }
        lastScreen = nil
        wakeAt = 0
    }

    func update(_ ride: Voyage, screen: Screen, book: Journal, tension: Double) {
        music = book.music
        effects = book.effects
        if screen == .paused || (!music && !effects) {
            if lastScreen != nil || engine.isRunning { stop() }
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        guard start(at: now) else { return }
        strings.outputVolume = music ? 0.78 : 0
        air.outputVolume = effects ? 0.88 : 0
        let sailing = screen == .riding
        let speed = sailing ? Float(min(1, ride.forwardSpeed/38)) : 0
        let lean = sailing ? Float(max(-1, min(1, ride.lateral/16))) : 0
        let lift = sailing ? Float(min(1, ride.altitude/1.6)) : 0
        let gust: Float = 0.045 + 0.34*speed + 0.16*abs(lean) + 0.23*lift + (ride.ridingWake ? 0.22 : 0)
        wind.volume += (gust-wind.volume)*0.18
        wind.pan = -lean*0.58
        let strain = screen == .drawing ? Float(tension)*0.48 : 0
        bow.volume += (strain-bow.volume)*0.22
        region = (sailing || screen == .logbook) ? ride.zone : 0
        chain = ride.chain
        arrived = ride.arrived
        if screen != lastScreen {
            if sailing { beat = 0; pickup = 0; nextBeat = now }
            lastScreen = screen
        }
        guard now >= nextBeat else { return }
        // Play a half-beat at a time. Missed beats are dropped on a slow frame.
        nextBeat = now + (sailing ? 30/(76 + Double(speed)*42) : 0.55)
        if music {
            let bar = (beat/8) % 4
            let key = Resonance.roots[region][bar]
            let pan: Float = beat % 4 == 0 ? -0.32 : 0.32
            switch beat % 8 {
            case 0: note(key, 0.72, 0)
            case 3: note(key+4, 0.36, pan)
            case 4 where sailing: note(key+1, 0.40, pan)
            case 6 where sailing || bar % 2 == 0: note(key+6, 0.27, pan)
            case 7 where sailing && chain >= 2: note(key+8, 0.22, -pan)
            default: break
            }
            if sailing && beat % 4 == 0 && speed > 0.35 {
                note(key+5, 0.24*speed, -lean)
            }
        }
        beat = (beat+1) % 32
    }

    func play(_ signal: Signal) {
        guard engine.isRunning, lastScreen != nil else { return }
        switch signal {
        case .spring: hit(.spring, 0.85); note(0, 0.7)
        case .leap: hit(.lift, 0.74)
        case .settle: hit(.knock, 0.65)
        case .breach: hit(.bellow, 0.96)
        case .perfect: hit(.spray, 0.92)
        case .shortcut: hit(.spray, 0.94); hit(.click, 0.84)
        case .rock: hit(.crack, 0.95)
        case .amber:
            let key = [8, 9, 11, 12, 14, 11][pickup%6]
            let pan: Float = pickup.isMultiple(of: 2) ? -0.24 : 0.24
            note(key, 0.50, pan)
            hit(.click, 0.20)
            pickup = (pickup+1)%6
        case .current:
            hit(.lift, 0.64)
            note(5, 0.45, -0.3)
            note(8+min(5,chain), 0.4, 0.3)
        case .landfall:
            note(arrived ? 5 : 1, 0.54)
            note(arrived ? 10 : 5, 0.4, -0.3)
            hit(.knock, 0.45)
        case .purchase:
            hit(.click, 0.35)
            note(9, 0.30, -0.2)
            note(13, 0.22, 0.2)
        }
    }

    private func note(_ key: Int, _ volume: Float, _ pan: Float = 0) {
        guard music else { return }
        let player = notes[noteIndex]
        noteIndex = (noteIndex+1)%notes.count
        strike(player, keys[key], volume, pan)
    }

    private func hit(_ sound: Resonance.Sound, _ volume: Float) {
        guard effects else { return }
        let player = hits[hitIndex]
        hitIndex = (hitIndex+1)%hits.count
        strike(player, impacts[sound.rawValue], volume, 0)
    }

    private func strike(_ player: AVAudioPlayerNode, _ buffer: AVAudioPCMBuffer, _ volume: Float, _ pan: Float) {
        player.volume = volume
        player.pan = pan
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !player.isPlaying { player.play() }
    }
}

// Low keys resonate like a hollow wooden body. As the speed increases the
// tighter, brighter partials of the upper register come into play.
enum Resonance {
    static let rate = 24_000.0
    static let frequencies = [73.42, 87.31, 98.00, 110.0, 130.81, 146.83, 174.61,
                              196.0, 220.0, 261.63, 293.66, 349.23, 392.0, 440.0, 523.25]
    static let roots = [[0, 2, 4, 3], [1, 4, 2, 0], [3, 2, 4, 0]]
    enum Sound: Int, CaseIterable { case wind, tension, spring, lift, knock, crack, click, bellow, spray }

    private static func render(_ duration: Double, _ sample: (Double) -> Double) -> AVAudioPCMBuffer {
        let count = Int(rate*duration)
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = buffer.frameCapacity
        let out = buffer.floatChannelData![0]
        for index in 0..<count {
            let fade = min(1, Double(min(index, count-index-1))/90)
            out[index] = Float(fade*sample(Double(index)/rate))
        }
        return buffer
    }

    static func key(_ frequency: Double) -> AVAudioPCMBuffer {
        let duration = frequency < 145 ? 3.8 : 2.15
        let decay = exp(-5.9/(duration*rate))
        let bloom = frequency < 145 ? 0.014 : 0.0025
        let radians = frequency*Double.pi*2
        var amplitude = 1.0
        return render(duration) { t in
            amplitude *= decay
            let phase = t*radians
            let body = sin(phase) + 0.37*sin(phase*1.003) + 0.2*sin(phase*2.004)
            let sparkle = 0.26*sin(phase*3.01) + 0.12*sin(phase*5.08)
            let a = amplitude
            return min(t/bloom,1)*0.29*a*(body+a*a*sparkle)
        }
    }

    static func effect(_ sound: Sound) -> AVAudioPCMBuffer {
        var seed: UInt32 = 73339
        var slow = 0.0, fast = 0.0
        let seconds = [3.0, 1.0, 0.64, 0.58, 0.48, 0.64, 0.12, 1.92, 0.84][sound.rawValue]
        return render(seconds) { t in
            seed = 1664525 &* seed &+ 1013904223
            let random = Double(seed)/2147483648 - 1
            slow += 0.046*(random-slow)
            fast += 0.35*(random-fast)
            let air = slow + 0.16*(fast-slow)
            let p = 2*Double.pi*t
            let r = t/seconds
            switch sound {
            case .bellow:
                // A breath of spray over a rough descending throat resonance.
                let phase = p*(92 - 18*r) + 0.9*sin(p*4.3) + slow*0.8
                let throat = 0.24*sin(phase) + 0.11*sin(phase*2.02)
                return (throat + 0.35*slow)*sin(Double.pi*r) + 0.57*air*exp(-4*r)
            case .spray:
                let rush = air * (0.55 + 0.45*sin(p*7))
                return (0.61*rush + 0.25*fast)*sin(Double.pi*sqrt(r))
            case .wind: return 0.78*air*(0.71+0.2*sin(p*2/3)+0.09*sin(p*5/3))
            case .tension: return 0.22*air+0.09*sin(p*183+sin(p*4))+0.05*sin(p*370)
            case .spring: return (0.57*sin(p*(235-132*r))+0.56*fast)*exp(-6.5*r)
            case .lift: return 0.86*air*sin(Double.pi*r)
            case .knock: return (0.52*sin(p*(104-42*r))+0.52*fast)*exp(-7*r)
            case .crack: return (0.46*sin(p*(68-29*r))+0.26*sin(p*119)+0.62*fast)*exp(-6*r)
            case .click: return (0.33*sin(p*906)+0.34*fast)*exp(-7*r)
            }
        }
    }
}
