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
    @Published var selectedBoard = Legend.classic
    @Published var clubTab = 0
    @Published var advancedTips = false
    @Published private(set) var rival: GhostTrace?
    private var trace = GhostTrace()
    let keyboard = SurfKeyboard()
    #if os(macOS)
    let hasKeyboard = true
    #else
    @Published var hasKeyboard = false
    #endif
    private var held = Set<SurfKey>()
    private var keyboardCharge = false
    private let store: UserDefaults
    private let drawCourse: (Int?) -> Int
    private var start = 0.0, previous = 0.0, accumulator = 0.0
    private var foreground = true
    private var returnTo: Screen = .harbor
    private var ticket = false
    private let instrument: Instrument?
    var isTitle: Bool { !ticket }
    var newRecord = false
    init(store: UserDefaults = .standard, audible: Bool = true,
         drawCourse: @escaping (Int?) -> Int = CourseLayout.draw) {
        self.store = store
        self.drawCourse = drawCourse
        book = Journal.load(store)
        instrument = audible ? Instrument() : nil
        book.importFinishes()
        ride = Voyage(level: book.lastLevel ?? .coast)
        prepareRace()
    }
    var canRideAtNight: Bool { best(for:ride.level) == Int(Voyage.goal) }
    private func prepareRace() {
        ride.board = book.legend
        ride.night = canRideAtNight && book.collection.moonlight
        rival = GhostTrace.load(ride.level,night:ride.night,from:store)
    }
    func toggleNight() {
        guard screen == .harbor, canRideAtNight else { return }
        book.collection.moonlight.toggle()
        book.save(store)
        prepareRace()
    }
    func toggleGhost() {
        guard screen == .harbor, rival != nil else { return }
        book.collection.ghost.toggle()
        book.save(store)
    }
    func chooseBoard(_ board: Legend) {
        guard screen == .club, book.equip(board) else { return }
        selectedBoard = board
        book.save(store)
        if returnTo == .harbor { ride.board = book.legend }
        signal(.purchase)
    }
    func perform(_ move: Trick) {
        if screen == .riding && ride.perform(move) { signal(.leap) }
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
        // The run has already ended and banked. Never advance its physics,
        // ghost or rewards during the short visual aftermath.
        if screen == .logbook && ride.animatingCrash {
            clock += dt
            ride.advanceCrash(dt)
        }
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
            trace.record(next)
            if let rival, book.collection.ghost {
                next.ghost = rival.sample(at:next.time)
                next.split = rival.lead(at:next.distance,time:next.time)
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
        case (.harbor,.b), (.logbook,.b): show(.club)
        case (.harbor,.n): toggleNight()
        case (.harbor,.r): toggleGhost()
        case (.riding,.j): perform(.spin)
        case (.riding,.k): perform(.flip)
        case (.riding,.l): perform(.grab)
        case (.club,.a), (.club,.d): clubTab = 1 - clubTab
        case (.club,.up), (.club,.down), (.club,.left), (.club,.right):
            guard clubTab == 0 else { return false }
            let all = Legend.allCases
            let delta = (key == .left || key == .up) ? -1 : 1
            selectedBoard = all[(selectedBoard.rawValue + all.count + delta) % all.count]
        case (.club,.enter) where clubTab == 0: chooseBoard(selectedBoard)
        case (.club,.escape): back()
        case (.guide,.left), (.guide,.right), (.guide,.a), (.guide,.d): advancedTips.toggle()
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
        prepareRace()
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
        trace = GhostTrace()
        // A cancelled draw never gets here. Save both choices per level
        // so a retry also changes the course after relaunching the app.
        let key = "tidefall.strikes.v1.\(ride.level.rawValue)"
        let layout = DisasterStrike.draw(ride.level,after:store.object(forKey:key) as? Int)
        let courseKey = "tidefall.course.v1.\(ride.level.rawValue)"
        let variant = drawCourse(store.object(forKey:courseKey) as? Int)
        ride.launch(tension,gear:book,pattern:layout,variant:variant)
        store.set(variant,forKey:courseKey)
        store.set(layout,forKey:key)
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
        ride.stamps = book.award(ride)
        ride.earned += ride.stamps.reduce(0) { $0 + $1.bonus }
        ride.newBestTime = trace.saveIfFaster(ride,night:ride.night,to:store)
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
        prepareRace()
        screen = .harbor
    }
    func show(_ page: Screen) {
        guard [.outfitter,.settings,.guide,.club].contains(page) else { return }
        if page == .club {
            selectedBoard = book.legend
            clubTab = 0
        }
        if page == .guide { advancedTips = false }
        returnTo = screen
        screen = page
    }
    func back() {
        if screen == .outfitter || screen == .club {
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
