import Foundation
import GameController
#if os(macOS)
import AppKit
import Carbon.HIToolbox
#endif

extension Checks {
    @MainActor static func keyboard(_ defaults: UserDefaults) {
        let game = Session(store: defaults, audible: false)
        var now = 100.0
        func frames(_ count: Int) {
            for _ in 0..<count {
                now += 1.0 / 60
                game.advance(to: now)
            }
        }
        func down(_ key: SurfKey) { _ = game.key(key, down: true) }
        func up(_ key: SurfKey) { _ = game.key(key, down: false) }
        func press(_ key: SurfKey) { down(key); up(key) }

        frames(1)
        game.beginDraw()
        press(.space)
        game.clearKeys()
        precondition(game.screen == .drawing, "Keyboard must not release or cancel a touch charge")
        game.cancelDraw()
        down(.space)
        game.release()
        game.cancelDraw()
        precondition(game.screen == .drawing, "Touch must not release or cancel a keyboard charge")
        press(.escape)
        up(.space)
        precondition(game.screen == .harbor)
        down(.space)
        frames(24)
        precondition(game.screen == .drawing && game.tension > 0)
        game.active(false)
        frames(60)
        game.active(true)
        up(.space)
        precondition(game.screen == .harbor && game.tension == 0)

        down(.space)
        frames(36)
        down(.space) // Auto-repeat must not reset the start of the charge.
        frames(32)
        precondition(game.screen == .drawing && game.tension == 1)
        up(.space)
        precondition(game.screen == .riding && game.ride.speed >= 29)
        frames(60)
        precondition(game.ride.altitude == 0 && game.ride.distance > 0)
        press(.g)
        precondition(game.screen == .riding)

        down(.left)
        down(.d)
        frames(20)
        precondition(abs(game.ride.x) < 0.1, "Opposite steering keys should cancel")
        up(.d)
        frames(12)
        let firstTurn = game.ride.x
        precondition(firstTurn < -0.1)
        down(.a)
        up(.left)
        frames(12)
        precondition(game.ride.x < firstTurn - 0.1, "A remains held after releasing Left")
        up(.a)
        frames(45)
        let settled = game.ride.x
        frames(18)
        precondition(abs(settled) < Voyage.width && abs(game.ride.x - settled) < 0.1,
                     "Steering should settle away from the boundary on release")
        down(.right)
        frames(20)
        precondition(game.ride.x > settled + 0.1)

        down(.escape)
        down(.escape)
        up(.escape)
        let pausedAt = game.ride.distance
        frames(45)
        precondition(game.screen == .paused && game.ride.distance == pausedAt)
        up(.right)
        press(.p)
        frames(45)
        precondition(game.screen == .riding && game.ride.distance > pausedAt)
        press(.p)
        precondition(game.screen == .paused)
        press(.escape)
        precondition(game.screen == .riding)

        for key in [SurfKey.space, .w, .up] {
            precondition(game.ride.altitude == 0)
            down(key)
            frames(10)
            precondition(game.ride.altitude > 0, "Jump must leave the water")
            frames(65)
            down(key) // Auto-repeat after landing must not jump again.
            frames(8)
            precondition(game.ride.altitude == 0 && game.ride.vertical == 0)
            up(key)
        }

        for _ in 0..<160 where game.screen == .riding { frames(60) }
        precondition(game.screen == .logbook && game.book.bank > 0)
        let balance = game.book.bank
        press(.g)
        precondition(game.screen == .outfitter)
        press(.escape)
        precondition(game.screen == .logbook && game.book.bank == balance)
        press(.enter)
        precondition(game.screen == .harbor && game.ride.distance == 0)
        down(.space)
        frames(18)
        up(.space)
        frames(12)
        precondition(game.screen == .riding && game.ride.distance > 0 && game.book.bank == balance)
        precondition(abs(game.ride.x) < 0.1, "Replay must start with neutral steering")
        down(.right)
        frames(8)
        game.active(false)
        game.active(true)
        press(.p)
        let stopped = game.ride.x
        frames(60)
        precondition(abs(game.ride.x - stopped) < 0.1, "A missing key-up must not leave the board turning")
        print("PASS keyboard charge, interruption, steering, aliases, pause, jumps, key repeats and replay")
        #if os(macOS)
        nativeKeys(defaults)
        #endif
        shopKeys(defaults)
        straightLine(defaults)
        levelKeys(defaults)
    }

    @MainActor static func levelKeys(_ defaults: UserDefaults) {
        let game = Session(store:defaults, audible:false)
        game.book = Journal()
        func press(_ key: SurfKey) {
            precondition(game.key(key, down:true))
            precondition(game.key(key, down:false))
        }
        let keys: [SurfKey] = [.one, .two, .three, .four, .five, .six, .seven, .eight, .nine, .zero]
        precondition(Level.allCases.count == keys.count)
        for (index, key) in keys.enumerated() {
            press(key)
            let level = Level.allCases[index]
            precondition(game.ride.level == level && game.best(for:level) == 0)
            game.accessibleLaunch()
            precondition(!game.key(index == 0 ? .two : .one, down:true))
            game.cycleLevel(1)
            precondition(game.ride.level == level)
            game.ride.distance = Double((index + 1) * 100)
            game.bankRun()
            precondition(game.newRecord && !game.canAdvance)
            press(.enter)
            precondition(game.screen == .harbor && game.ride.level == level)
        }
        let saved = Session(store:defaults, audible:false)
        precondition(saved.ride.level == .comet)
        for level in Level.allCases {
            precondition(saved.best(for:level) == level.rawValue * 100)
        }
        press(.right)
        precondition(game.ride.level == .coast)
        press(.left)
        precondition(game.ride.level == .comet)
        game.cycleLevel(1)
        // Isolate results navigation from the separate full-ride physics tests.
        for level in Level.allCases {
            precondition(game.ride.level == level)
            game.accessibleLaunch()
            game.ride.distance = Voyage.goal
            game.bankRun()
            precondition(game.canAdvance == (level != .comet))
            precondition(game.best(for:level) == Int(Voyage.goal))
            press(.enter)
        }
        precondition(game.screen == .harbor && game.ride.level == .comet)
        game.key(.right, down:true)
        game.key(.right, down:true)
        precondition(game.ride.level == .coast)
        game.accessibleLaunch()
        game.advance(to:100)
        game.advance(to:100.1)
        precondition(game.ride.x == 0 && game.ride.lateral == 0 && !game.isHeld(.right))
        print("PASS ten harbor keys, independent records, wraparound, progression and neutral launch")
    }

    @MainActor static func straightLine(_ defaults: UserDefaults) {
        for level in Level.allCases {
            let left = Session(store: defaults, audible: false)
            let right = Session(store: defaults, audible: false)
            let pair = [left, right]
            var now = 100.0
            func frames(_ count: Int, centered: Bool = false) {
                for _ in 0..<count {
                    now += 1.0 / 60
                    for game in pair {
                        game.advance(to: now)
                        if centered {
                            precondition(game.ride.x == 0 && game.ride.lateral == 0 && game.ride.target == 0,
                                         "Launch and jump must stay centered on \(level)")
                        }
                    }
                }
            }
            for game in pair {
                game.book = Journal()
                game.select(level)
                game.advance(to: now)
                game.key(.space, down: true)
            }
            frames(66)
            for game in pair { game.key(.space, down: false) }
            frames(60, centered: true)
            for game in pair {
                precondition(game.ride.level == level && game.ride.distance > 0 && game.ride.altitude == 0)
                game.key(.space, down: true)
                game.key(.space, down: false)
            }
            frames(30, centered: true)
            precondition(pair.allSatisfy { $0.ride.altitude > 0 })
            frames(42, centered: true)
            precondition(pair.allSatisfy { $0.ride.altitude == 0 })
            left.key(.left, down: true)
            right.key(.d, down: true)
            frames(3)
            precondition(left.ride.carve < -0.15 && right.ride.carve > 0.15)
            frames(9)
            precondition(left.ride.carve < -0.76 && abs(left.ride.carve + right.ride.carve) < 0.0001)
            let stopped = right.ride.x
            precondition(stopped > 0.1 && abs(left.ride.x + stopped) < 0.0001, "Steering must be symmetric")
            left.key(.left, down: false)
            right.active(false)
            precondition(right.screen == .paused && !right.isHeld(.d))
            right.active(true)
            right.resume()
            for _ in 0..<90 {
                frames(1)
                precondition(pair.allSatisfy { $0.screen == .riding })
                precondition(left.ride.x == -stopped && right.ride.x == stopped,
                             "Release and focus loss must both stop steering on \(level)")
            }
            precondition(pair.allSatisfy { abs($0.ride.carve) < 0.001 })
        }
        print("PASS straight launch, jump, mirrored carve response, release and focus loss on all levels")
    }

    @MainActor static func shopKeys(_ defaults: UserDefaults) {
        let game = Session(store: defaults, audible: false)
        game.book = Journal()
        func press(_ key: SurfKey) {
            precondition(game.key(key, down: true))
            precondition(game.key(key, down: false))
        }
        press(.g)
        precondition(game.screen == .outfitter && game.selectedGear == .sling)
        press(.enter)
        precondition(game.book == Journal(), "Insufficient amber must not change gear or balance")
        press(.up)
        press(.left)
        precondition(game.selectedGear == .sling)
        press(.right)
        precondition(game.selectedGear == .springs)
        press(.down)
        precondition(game.selectedGear == .magnet)
        press(.down)
        press(.down)
        precondition(game.selectedGear == .guardRails)
        press(.left)
        precondition(game.selectedGear == .fin)
        press(.up)
        precondition(game.selectedGear == .board)

        game.book.bank = 1000
        let firstPrice = game.book.cost(.board)!
        game.key(.enter, down: true)
        let once = game.book
        precondition(once.bank == 1000 - firstPrice && once.rig[Gear.board.rawValue] == 1)
        game.key(.enter, down: true)
        precondition(game.book == once, "Held Enter must only buy one rank")
        game.key(.enter, down: false)
        press(.enter)
        precondition(game.book.bank == once.bank - once.cost(.board)!)
        game.buy(.magnet)
        precondition(game.selectedGear == .magnet && game.book == Journal.load(defaults))
        press(.d)
        precondition(game.gearPage == 1 && game.selectedGear.rawValue == 6)
        press(.right)
        press(.down)
        precondition(game.selectedGear.rawValue == 10)
        press(.enter)
        precondition(game.book.rig[10] == 1)
        press(.three)
        press(.right)
        press(.down)
        press(.down)
        precondition(game.gearPage == 2 && game.selectedGear.rawValue == 17)
        press(.enter)
        precondition(game.book.rig[17] == 1 && Journal.load(defaults) == game.book)
        press(.left)
        precondition(game.selectedGear.rawValue == 14)
        press(.d)
        precondition(game.gearPage == 0)
        press(.two)
        precondition(game.gearPage == 1)
        press(.one)
        precondition(game.gearPage == 0)
        game.key(.a, down:true)
        game.key(.a, down:true)
        precondition(game.gearPage == 2)
        game.key(.left, down: true)
        press(.escape)
        precondition(game.screen == .harbor && !game.isHeld(.left) && !game.isHeld(.a))
        print("PASS gear navigation, purchase cost, key repeats, insufficient amber and return")
    }

    #if os(macOS)
    @MainActor static func nativeKeys(_ defaults: UserDefaults) {
        let game = Session(store: defaults, audible: false)
        var now = 100.0
        func frames(_ count: Int) {
            for _ in 0..<count {
                now += 1.0 / 60
                game.advance(to: now)
            }
        }
        func send(_ code: Int, _ down: Bool, repeated: Bool = false,
                  flags: NSEvent.ModifierFlags = [], handled: Bool = true) {
            let event = NSEvent.keyEvent(with: down ? .keyDown : .keyUp, location: .zero,
                modifierFlags: flags, timestamp: now, windowNumber: 0, context: nil,
                characters: "", charactersIgnoringModifiers: "", isARepeat: repeated, keyCode: UInt16(code))!
            precondition((SurfKeyboard.route(event, to: game) == nil) == handled)
        }
        for (mac, hardware, mapped) in [
            (kVK_LeftArrow, GCKeyCode.leftArrow, SurfKey.left), (kVK_RightArrow, .rightArrow, .right),
            (kVK_ANSI_1, .one, .one), (kVK_ANSI_2, .two, .two),
            (kVK_ANSI_3, .three, .three), (kVK_ANSI_4, .four, .four), (kVK_ANSI_5, .five, .five),
            (kVK_ANSI_6, .six, .six), (kVK_ANSI_7, .seven, .seven), (kVK_ANSI_8, .eight, .eight),
            (kVK_ANSI_9, .nine, .nine), (kVK_ANSI_0, .zero, .zero),
            (kVK_DownArrow, .downArrow, .down), (kVK_ANSI_G, .keyG, .g),
            (kVK_ANSI_A, .keyA, .a), (kVK_ANSI_D, .keyD, .d), (kVK_ANSI_W, .keyW, .w),
            (kVK_UpArrow, .upArrow, .up), (kVK_Space, .spacebar, .space), (kVK_Escape, .escape, .escape),
            (kVK_ANSI_P, .keyP, .p), (kVK_Return, .returnOrEnter, .enter), (kVK_ANSI_KeypadEnter, .keypadEnter, .enter)
        ] {
            precondition(SurfKey.mac[mac] == mapped && SurfKey.hardware[hardware] == mapped)
        }
        frames(1)
        send(kVK_Space, true, flags: .command, handled: false)
        send(kVK_Space, false, handled: false)
        precondition(game.screen == .harbor)
        send(kVK_Space, true)
        frames(64)
        send(kVK_Space, true, repeated: true)
        send(kVK_Space, false)
        precondition(game.screen == .riding && game.ride.speed == 29)

        // Cover the entire course using only native key events, including key-up between turns.
        var steering: Int?
        for _ in 0..<1600 {
            guard game.screen == .riding else { break }
            let ride = game.ride
            let lane = Voyage.course[ride.passed...].first { $0.kind == .current }?.x ?? ride.x
            let offset = lane - ride.x
            let desired: Int? = abs(offset) < 0.9 ? nil : (offset < 0 ? kVK_LeftArrow : kVK_RightArrow)
            if desired != steering {
                if let steering { send(steering, false) }
                if let desired { send(desired, true) }
                steering = desired
            }
            frames(6)
        }
        precondition(game.screen == .logbook && game.ride.arrived && game.ride.reefs == 0)
        send(kVK_ANSI_G, true)
        send(kVK_ANSI_G, false)
        send(kVK_RightArrow, true)
        send(kVK_RightArrow, false)
        send(kVK_DownArrow, true)
        send(kVK_DownArrow, false)
        precondition(game.screen == .outfitter && game.selectedGear == .magnet)
        let before = game.book
        send(kVK_Return, true)
        send(kVK_Return, true, repeated: true)
        send(kVK_Return, false)
        precondition(game.book.bank == before.bank - before.cost(.magnet)!)
        send(kVK_Escape, true)
        send(kVK_Escape, false)
        precondition(game.canAdvance)
        send(kVK_Return, true)
        send(kVK_Return, false)
        precondition(game.screen == .harbor)
        print("PASS Mac key events, system shortcuts, hardware mappings and a 1,500 m keyboard-only ride")
    }
    #endif
}
