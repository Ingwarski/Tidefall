import SwiftUI
#if os(iOS)
import UIKit
#endif

@MainActor
final class Session: ObservableObject {
    @Published var screen: Screen = .harbor
    @Published var book: Journal
    @Published var ride = Voyage()
    @Published var clock = 0.0
    @Published var tension = 0.0
    private let store: UserDefaults
    private var start = 0.0, previous = 0.0, accumulator = 0.0
    private var foreground = true
    private var returnTo: Screen = .harbor
    private var ticket = false
    private let instrument: Instrument?
    var isTitle: Bool { !ticket }
    var newRecord = false
    init(store: UserDefaults = .standard, audible: Bool = true) {
        self.store = store
        book = Journal.load(store)
        instrument = audible ? Instrument() : nil
    }
    func advance(to now: Double) {
        guard foreground else { return }
        defer { previous = now }
        guard previous > 0 else {
            instrument?.update(ride, screen: screen, book: book, tension: tension)
            return
        }
        let dt = min(0.1, max(0, now-previous))
        if screen == .harbor || screen == .drawing || screen == .riding { clock += dt }
        if screen == .drawing { tension = Voyage.tension(clock-start) }
        if screen == .riding {
            accumulator += dt
            var next = ride
            var events = [Signal]()
            while accumulator >= 1.0/120, !next.finished {
                events += next.step(1.0/120, gear: book)
                accumulator -= 1.0/120
            }
            ride = next
            if !events.isEmpty { instrument?.update(ride, screen:screen, book:book, tension:tension) }
            for e in events { signal(e) }
            if ride.finished { bankRun() }
        }
        instrument?.update(ride, screen:screen, book:book, tension:tension)
    }
    func beginDraw() {
        guard screen == .harbor else { return }
        start = clock
        screen = .drawing
    }
    func accessibleLaunch() {
        guard screen == .harbor else { return }
        beginDraw()
        tension = 1
        release()
    }
    func release() {
        guard screen == .drawing else { return }
        ticket = true
        ride.launch(tension, gear:book)
        tension = 0
        accumulator = 0
        screen = .riding
        signal(.spring)
    }
    func cancelDraw() {
        guard screen == .drawing else { return }
        tension = 0
        screen = .harbor
    }
    private var anchor: Double?
    private var jumped = false
    func drag(offset: Double, up: Bool) {
        guard screen == .riding else { return }
        // Let a tap or vertical flick jump without braking a previous turn.
        if anchor != nil || abs(offset) > 0.19 {
            if anchor == nil { anchor = ride.x }
            steer((anchor ?? ride.x) + offset)
        }
        if up && !jumped {
            jumped = true
            leap()
        }
    }
    func endDrag(tap: Bool) {
        if !jumped && tap { leap() }
        anchor = nil
        jumped = false
    }
    func steer(_ x: Double) {
        if screen == .riding { ride.steer(x) }
    }
    func leap() {
        if screen == .riding && ride.jump() { signal(.leap) }
    }
    func pause() {
        guard screen == .riding else { return }
        endDrag(tap:false)
        screen = .paused
        ride.target = ride.x
        instrument?.stop()
    }
    func resume() {
        guard screen == .paused else { return }
        previous = 0
        screen = .riding
    }
    func active(_ active: Bool) {
        foreground = active
        previous = 0
        if !active {
            cancelDraw()
            pause()
            instrument?.stop()
        }
    }
    func bankRun() {
        guard ticket, screen == .paused || screen == .riding else { return }
        newRecord = Int(ride.distance) > book.best
        book.best = max(Int(ride.distance),book.best)
        book.bank = min(99999999,book.bank + ride.haul)
        if ride.arrived { book.passages = min(99999999,book.passages+1) }
        book.save(store)
        screen = .logbook
    }
    func harbor() {
        endDrag(tap:false)
        ticket = false
        ride = Voyage()
        screen = .harbor
    }
    func show(_ page: Screen) {
        guard [.outfitter,.settings,.guide].contains(page) else { return }
        returnTo = screen
        screen = page
    }
    func back() { screen = returnTo }
    func buy(_ item: Gear) {
        guard screen == .outfitter, book.buy(item) else { return }
        book.save(store)
        signal(.purchase)
    }
    func toggle(_ key: WritableKeyPath<Journal,Bool>) {
        book[keyPath:key].toggle()
        book.save(store)
        instrument?.update(ride, screen:screen, book:book, tension:tension)
    }
    private func signal(_ event: Signal) {
        instrument?.play(event)
        #if os(iOS)
        if book.haptics && event != .amber {
            UIImpactFeedbackGenerator(style:event == .rock ? .heavy : .light).impactOccurred()
        }
        #endif
    }
}
