import SwiftUI
#if os(iOS)
import UIKit
#endif

@MainActor
final class Session: ObservableObject {
    @Published var screen: Screen = .harbor
    @Published var book: Journal
    @Published var selectedGear: Gear = .sling
    @Published var ride = Voyage()
    @Published var clock = 0.0
    @Published var tension = 0.0
    let keyboard = SurfKeyboard()
    #if os(macOS)
    let hasKeyboard = true
    #else
    @Published var hasKeyboard = false
    #endif
    private var held = Set<SurfKey>()
    private var keyboardCharge = false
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
        ride = Voyage(level: book.lastLevel ?? .coast)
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
            let direction = steeringDirection
            var next = ride
            var events = [Signal]()
            while accumulator >= 1.0/120, !next.finished {
                // A moving target uses the same turn rate and fin upgrades as dragging.
                if direction != 0 { next.steer(next.x + 2 * direction) }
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
    private var steeringDirection: Double {
        let left = held.contains(.left) || held.contains(.a)
        let right = held.contains(.right) || held.contains(.d)
        return left == right ? 0 : (left ? -1 : 1)
    }
    func isHeld(_ key: SurfKey) -> Bool { held.contains(key) }
    private func stopSteering() {
        guard screen == .riding else { return }
        // Cancel the turn velocity as well as the target, so release holds this line.
        ride.target = ride.x
        ride.lateral = 0
    }
    func clearKeys() {
        if steeringDirection != 0 { stopSteering() }
        held.removeAll()
        cancelDraw(keyboard: true)
    }
    @discardableResult
    func key(_ key: SurfKey, down: Bool) -> Bool {
        guard foreground else { return false }
        if !down {
            let prior = steeringDirection
            guard held.remove(key) != nil else { return false }
            if prior != 0 && steeringDirection == 0 { stopSteering() }
            if key == .space { release(keyboard: true) }
            return true
        }
        guard !held.contains(key) else { return true }
        switch (screen, key) {
        case (.harbor, .left), (.harbor, .right): cycleLevel(key == .left ? -1 : 1)
        case (.harbor, .space): beginDraw(keyboard: true)
        case (.drawing, .escape) where keyboardCharge: cancelDraw(keyboard: true)
        case (.riding, .space), (.riding, .up), (.riding, .w): leap()
        case (.riding, .left), (.riding, .right), (.riding, .a), (.riding, .d),
             (.drawing, .left), (.drawing, .right), (.drawing, .a), (.drawing, .d):
            held.insert(key)
            if steeringDirection == 0 { stopSteering() }
            return true
        case (.riding, .escape), (.riding, .p): pause()
        case (.paused, .escape), (.paused, .p): resume()
        case (.logbook, .enter): continueRide()
        case (.harbor, .g), (.logbook, .g): show(.outfitter)
        case (.harbor, _):
            guard let index = SurfKey.levelKeys.firstIndex(of:key), let level = Level(rawValue:index+1) else { return false }
            select(level)
        case (.outfitter, .a), (.outfitter, .d):
            let pages = Gear.allCases.count / Self.gearPageSize
            selectGearPage((gearPage + pages + (key == .a ? -1 : 1)) % pages)
        case (.outfitter, .one): selectGearPage(0)
        case (.outfitter, .two): selectGearPage(1)
        case (.outfitter, .three): selectGearPage(2)
        case (.outfitter, .up), (.outfitter, .down), (.outfitter, .left), (.outfitter, .right):
            moveGear(key)
        case (.outfitter, .enter): buy(selectedGear)
        case (.settings, .escape), (.guide, .escape), (.outfitter, .escape): back()
        default: return false
        }
        held.insert(key)
        return true
    }
    func best(for level: Level) -> Int {
        book.best(for:level)
    }
    func cycleLevel(_ direction: Int) {
        let levels = Level.allCases
        let index = ride.level.rawValue - 1
        select(levels[(index + direction.signum() + levels.count) % levels.count])
    }
    func select(_ level: Level) {
        guard screen == .harbor, ride.level != level else { return }
        ride = Voyage(level:level)
        book.lastLevel = level
        book.save(store)
    }
    var canAdvance: Bool { screen == .logbook && ride.arrived && ride.level.next != nil }
    func continueRide() {
        guard screen == .logbook else { return }
        let next = canAdvance ? ride.level.next : nil
        harbor()
        if let next { select(next) }
    }
    func beginDraw(keyboard: Bool = false) {
        guard screen == .harbor else { return }
        // An arrow that chose a harbor must not start a turn at launch.
        held.subtract([.left, .right])
        keyboardCharge = keyboard
        start = clock
        screen = .drawing
    }
    func accessibleLaunch() {
        guard screen == .harbor else { return }
        beginDraw()
        tension = 1
        release()
    }
    func release(keyboard: Bool = false) {
        guard screen == .drawing, keyboardCharge == keyboard else { return }
        keyboardCharge = false
        ticket = true
        ride.launch(tension, gear:book)
        tension = 0
        accumulator = 0
        screen = .riding
        signal(.spring)
    }
    func cancelDraw(keyboard: Bool = false) {
        guard screen == .drawing, keyboardCharge == keyboard else { return }
        keyboardCharge = false
        tension = 0
        held.removeAll()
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
        clearKeys()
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
            clearKeys()
            cancelDraw()
            pause()
            instrument?.stop()
        }
    }
    func bankRun() {
        guard ticket, screen == .paused || screen == .riding else { return }
        let distance = Int(ride.distance)
        newRecord = distance > best(for:ride.level)
        if newRecord { book.record(distance, for:ride.level) }
        book.bank = min(99999999,book.bank + ride.haul)
        if ride.arrived { book.passages = min(99999999,book.passages+1) }
        book.save(store)
        clearKeys()
        screen = .logbook
    }
    func harbor() {
        endDrag(tap:false)
        ticket = false
        ride = Voyage(level:ride.level)
        screen = .harbor
    }
    func show(_ page: Screen) {
        guard [.outfitter,.settings,.guide].contains(page) else { return }
        returnTo = screen
        screen = page
    }
    func back() {
        if screen == .outfitter {
            // Don't steer the next ride with a held menu arrow.
            held.subtract([.left, .right, .up, .down, .a, .d])
        }
        screen = returnTo
    }
    private static let gearPageSize = 6
    var gearPage: Int { selectedGear.rawValue / Self.gearPageSize }
    func selectGearPage(_ page: Int) {
        guard screen == .outfitter, page != gearPage,
              (0..<(Gear.allCases.count / Self.gearPageSize)).contains(page) else { return }
        selectedGear = Gear.allCases[page * Self.gearPageSize]
    }
    private func moveGear(_ key: SurfKey) {
        // Each page has two columns, listed top to bottom.
        let rows = Self.gearPageSize / 2
        let start = gearPage * Self.gearPageSize
        let index = selectedGear.rawValue
        let row = index % rows
        switch key {
        case .left: selectedGear = Gear.allCases[start + row]
        case .right: selectedGear = Gear.allCases[start + rows + row]
        case .up where row > 0: selectedGear = Gear.allCases[index - 1]
        case .down where row < rows - 1: selectedGear = Gear.allCases[index + 1]
        default: break
        }
    }
    func buy(_ item: Gear) {
        guard screen == .outfitter else { return }
        selectedGear = item
        guard book.buy(item) else { return }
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
