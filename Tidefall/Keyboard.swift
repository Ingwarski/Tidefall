import GameController
#if os(macOS)
import AppKit
import Carbon.HIToolbox
#endif

enum SurfKey: Hashable {
    case space, left, right, a, d, up, down, w, escape, p, g, enter, b, r, n, j, k, l
    case one, two, three, four, five, six, seven, eight, nine, zero

    static let levelKeys: [SurfKey] = [.one, .two, .three, .four, .five, .six, .seven, .eight, .nine, .zero]

    static let hardware: [GCKeyCode: SurfKey] = [
        .one: .one, .two: .two, .three: .three, .four: .four, .five: .five,
        .six: .six, .seven: .seven, .eight: .eight, .nine: .nine, .zero: .zero,
        .spacebar: .space, .leftArrow: .left, .rightArrow: .right,
        .keyA: .a, .keyD: .d, .upArrow: .up, .keyW: .w,
        .downArrow: .down, .keyG: .g,
        .keyB: .b, .keyN: .n, .keyR: .r, .keyJ: .j, .keyK: .k, .keyL: .l,
        .escape: .escape, .keyP: .p, .returnOrEnter: .enter, .keypadEnter: .enter
    ]

    #if os(macOS)
    // Physical positions keep movement consistent across keyboard layouts.
    static let mac: [Int: SurfKey] = [
        kVK_ANSI_1: .one, kVK_ANSI_2: .two, kVK_ANSI_3: .three, kVK_ANSI_4: .four,
        kVK_ANSI_5: .five, kVK_ANSI_6: .six, kVK_ANSI_7: .seven, kVK_ANSI_8: .eight,
        kVK_ANSI_9: .nine, kVK_ANSI_0: .zero,
        kVK_Space: .space, kVK_LeftArrow: .left, kVK_RightArrow: .right,
        kVK_ANSI_A: .a, kVK_ANSI_D: .d, kVK_UpArrow: .up, kVK_ANSI_W: .w,
        kVK_DownArrow: .down, kVK_ANSI_G: .g,
        kVK_ANSI_B: .b, kVK_ANSI_N: .n, kVK_ANSI_R: .r,
        kVK_ANSI_J: .j, kVK_ANSI_K: .k, kVK_ANSI_L: .l,
        kVK_Escape: .escape, kVK_ANSI_P: .p, kVK_Return: .enter, kVK_ANSI_KeypadEnter: .enter
    ]
    #endif
}

@MainActor
final class SurfKeyboard {
    #if os(macOS)
    private var monitor: Any?
    func connect(to game: Session) {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak game] event in
            guard let game, NSApp.keyWindow?.isMainWindow == true else { return event }
            return Self.route(event, to: game)
        }
    }
    static func route(_ event: NSEvent, to game: Session) -> NSEvent? {
        let shortcut = !event.modifierFlags.intersection([.command, .control, .option]).isEmpty
        if event.type == .flagsChanged {
            // macOS can swallow key-up events during Command shortcuts.
            if event.modifierFlags.contains(.command) { game.clearKeys() }
            return event
        }
        let down = event.type == .keyDown
        guard !(down && shortcut), let key = SurfKey.mac[Int(event.keyCode)] else { return event }
        if down && event.isARepeat { return game.isHeld(key) ? nil : event }
        return game.key(key, down: down) ? nil : event
    }
    func disconnect(from game: Session) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        game.clearKeys()
    }
    #else
    private weak var input: GCKeyboardInput?
    func connect(to game: Session) {
        guard let device = GCKeyboard.coalesced, let keys = device.keyboardInput else { return }
        device.handlerQueue = .main
        input = keys
        game.hasKeyboard = true
        keys.keyChangedHandler = { [weak game, weak self] source, _, code, down in
            MainActor.assumeIsolated {
                guard let game, self?.input === source, let key = SurfKey.hardware[code] else { return }
                let shortcuts: [GCKeyCode] = [.leftGUI, .rightGUI, .leftControl, .rightControl, .leftAlt, .rightAlt]
                if down && shortcuts.contains(where: { source.button(forKeyCode: $0)?.isPressed == true }) { return }
                game.key(key, down: down)
            }
        }
    }
    func disconnect(from game: Session) {
        input?.keyChangedHandler = nil
        input = nil
        game.hasKeyboard = false
        game.clearKeys()
    }
    #endif
}
