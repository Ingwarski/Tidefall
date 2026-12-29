import AVFoundation
import Foundation

/// Original electronic score. Four stereo layers run on one sample clock.
/// The tails wrap into the beginning of each loop, including the echo taps.
struct TideScore {
    static let beat = 13_824   // 576 ms at 24 kHz, about 104 BPM
    static let format = AVAudioFormat(standardFormatWithSampleRate:Resonance.rate, channels:2)!
    let layers: [AVAudioPCMBuffer]

    // Leave the rhythm audible in the harbor. Under an arch let the synth
    // reflections come forward without interrupting the beat or restarting it.
    static func mix(_ ride: Voyage, sailing: Bool) -> SIMD4<Float> {
        let speed = sailing ? Float(min(1,ride.forwardSpeed/38)) : 0
        let cave = sailing && ride.underground
        let sky: Float = ride.night ? 0.92 : 0.78
        let drum: Float = (sailing ? 0.67 + speed*0.29 : 0.50) * (cave ? 0.68 : 1)
        let bass: Float = sailing ? 0.70 + speed*0.22 : 0.62
        let glow: Float = sailing ? 0.50 + 0.12*Float(ride.zone) + 0.09*speed : 0.49
        return SIMD4(drum,bass,cave ? 1 : sky,cave ? 1 : glow)
    }

    private static let tau = 2*Double.pi
    private static func pitch(_ midi: Int) -> Double { 440*pow(2,Double(midi-69)/12) }

    // The generator is used only while preparing the score, off the main thread.
    private static func voice(_ seconds: Double, attack: Double = 0.003,
                              _ sample: (Double) -> Double) -> [Float] {
        let rate = Resonance.rate
        let count = Int(rate*seconds)
        return (0..<count).map { i in
            let t = Double(i)/rate
            let env = min(1,t/attack,Double(count-1-i)/(0.018*rate))
            return Float(env*sample(t))
        }
    }

    private final class Track {
        let buffer: AVAudioPCMBuffer
        let length: Int
        init(bars: Int) {
            length = bars*4*beat
            let frames = AVAudioFrameCount(length)
            buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:frames)!
            buffer.frameLength = frames
            for ch in 0...1 { buffer.floatChannelData![ch].update(repeating:0,count:length) }
        }
        func put(_ samples: [Float], at beatNumber: Double, gain: Double, pan: Double = 0) {
            let channels = buffer.floatChannelData!
            let left = Float(gain*sqrt(1-pan)), right = Float(gain*sqrt(1+pan))
            var j = Int((beatNumber*Double(beat)).rounded()) % length
            for y in samples {
                channels[0][j] += left*y
                channels[1][j] += right*y
                j += 1
                if j == length { j = 0 }
            }
        }
        func duck(_ amount: Float) {
            let channels = buffer.floatChannelData!
            for i in 0..<beat {
                let t = Float(i)/Float(beat)
                let gain = 1 - amount * min(1,t*32) * exp(-6*t)
                for j in stride(from:i,to:length,by:beat) {
                    channels[0][j] *= gain
                    channels[1][j] *= gain
                }
            }
        }
    }

    private static func drums() -> Track {
        let track = Track(bars:4)
        var seed: UInt32 = 90317
        var low = 0.0
        func noise() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            let n = Double(seed)/2147483648 - 1
            low += 0.64*(n-low)
            return n-low
        }
        let kick = voice(0.39,attack:0.001) { t in
            let phase = tau*(55*t + 2.55*(1-exp(-52*t)))
            let body = sin(phase) + 0.17*sin(2*phase)*exp(-13*t)
            return body*exp(-11*t) + 0.085*noise()*exp(-105*t)
        }
        let rim = voice(0.32,attack:0.001) { t in
            let snap = 0.47*sin(tau*184*t)*exp(-39*t) + 0.22*sin(tau*342*t)*exp(-55*t)
            let rattle = t < 0.026 ? t.truncatingRemainder(dividingBy:0.009) : t-0.023
            return snap + noise()*(0.62*exp(-24*t)+0.47*exp(-150*rattle))
        }
        let hat = voice(0.16,attack:0.004) { t in noise()*exp(-31*t) }
        let brush = voice(0.24,attack:0.024) { t in noise()*exp(-17*t) }
        for beatIndex in 0..<16 {
            let t = Double(beatIndex)
            let n = beatIndex % 4
            track.put(kick,at:t,gain:[0.335,0.23,0.29,0.23][n])
            if !n.isMultiple(of:2) {
                track.put(rim,at:t+0.016,gain:0.105,pan:0.08)
                track.put(rim,at:t+0.073,gain:0.030,pan:-0.43)
                track.put(brush,at:t+0.021,gain:0.052,pan:0.46)
            }
            track.put(hat,at:t+0.514,gain:[0.069,0.050,0.077,0.056][n],pan:n == 2 ? 0.35 : -0.29)
            if beatIndex % 4 == 3 || beatIndex == 8 {
                track.put(hat,at:t+0.774,gain:0.033,pan:0.55)
            }
            if beatIndex == 6 || beatIndex == 14 { track.put(brush,at:t+0.49,gain:0.061,pan:0.32) }
        }
        return track
    }

    private static func lowNote(_ note: Int) -> [Float] {
        let f = pitch(note)
        return voice(0.64,attack:0.016) { t in
            let a = tau*f*t
            let filter = exp(-8*t)
            let body = sin(a)+0.33*sin(2*a)+0.18*filter*sin(3*a)+0.16*filter*sin(4*a)
            return tanh(1.14*body)*exp(-4.8*t)
        }
    }

    private static func bloom(_ note: Int) -> [Float] {
        let f = pitch(note)
        return voice(3.9,attack:0.24) { t in
            let a = tau*f*t
            let slow = 0.65*sin(tau*0.31*t)
            let wide = sin(a+slow)+0.63*sin(a*1.003-0.7*slow)
            let sheen = 0.31*sin(2*a+slow)+0.13*sin(3.002*a-slow)
            let release = max(0,t-1.65)
            return (wide+sheen)*exp(-0.89*release*release)*(0.87+0.13*sin(4.9*t))
        }
    }

    private static func pluck(_ note: Int) -> [Float] {
        let f = pitch(note)
        return voice(1.18,attack:0.013) { t in
            let a = tau*f*t
            let bright = 0.74*exp(-10*t)
            let round = sin(a + bright*sin(2.002*a)) + 0.30*sin(a*0.996)
            return (round+0.19*sin(2*a+0.3))*exp(-4.7*t)
        }
    }

    init() {
        let bass = Track(bars:8), pads = Track(bars:8), motif = Track(bars:16)
        let roots = [38,33,36,31,41,36,38,31]
        let harmony = [[53,60,64,69],[55,60,65,69],[52,55,62,69],[53,57,62,67],
                       [57,60,64,67],[55,60,62,64],[53,57,60,67],[55,57,62,65]]
        var lows = [Int:[Float]](), swells = [Int:[Float]](), bells = [Int:[Float]]()
        for bar in roots.indices {
            let start = Double(bar)*4
            let root = roots[bar]
            let rhythm: [(Double,Int,Double)] = [
                (0.015,root,0.186),(0.774,root+12,0.092),
                (1.52,root,0.204),(2.52,root,0.158),
                (bar.isMultiple(of:2) ? 3.25 : 3.51,bar % 4 == 3 ? root+7 : root+12,0.103)]
            for (offset,n,gain) in rhythm {
                if lows[n] == nil { lows[n] = Self.lowNote(n) }
                bass.put(lows[n]!,at:start+offset,gain:gain)
            }
            for (i,n) in harmony[bar].enumerated() {
                if swells[n] == nil { swells[n] = Self.bloom(n) }
                let pan = [-0.27,0.55,-0.66,0.28][i]
                pads.put(swells[n]!,at:start+0.035*Double(i),gain:0.045,pan:pan)
                pads.put(swells[n]!,at:start+0.27+0.042*Double(i),gain:0.013,pan:-pan)
            }
        }
        // The second phrase leaves room for the answering pickup tones.
        let calls: [[(Double,Int)]] = [
            [(0.5,69),(1.25,72),(2.75,67)], [(0.75,65),(2.5,64)],
            [(0.5,67),(2.25,62),(3.0,64)], [(1.5,62)],
            [(0.25,69),(1.5,72),(2.5,76)], [(1.25,74),(2.75,67)],
            [(0.5,65),(2.0,69)], [(0.75,67),(2.25,62)],
            [(1.5,72),(2.25,69)], [(0.5,64)],
            [(0.75,67),(1.5,69),(3.25,64)], [(1.25,62),(2.75,57)],
            [(0.5,65),(1.25,67),(3.0,69)], [(1.5,64),(2.25,62)],
            [(0.5,60),(1.5,65),(2.25,69)], [(1.25,67)]
        ]
        for (bar,phrase) in calls.enumerated() {
            for (index,call) in phrase.enumerated() {
                let (offset,n) = call
                if bells[n] == nil { bells[n] = Self.pluck(n) }
                let pan = (bar+index).isMultiple(of:2) ? 0.25 : -0.25
                for (echo,gain) in [0.112,0.038,0.019,0.009].enumerated() {
                    let t = Double(bar)*4+offset+0.75*Double(echo)
                    motif.put(bells[n]!,at:t,gain:gain,pan:echo.isMultiple(of:2) ? pan : -2.7*pan)
                }
            }
        }
        bass.duck(0.61)
        pads.duck(0.38)
        motif.duck(0.21)
        layers = [Self.drums().buffer,bass.buffer,pads.buffer,motif.buffer]
    }
}
