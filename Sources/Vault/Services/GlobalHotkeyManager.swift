import Cocoa
import Carbon.HIToolbox

/// Global hotkeys via CGEventTap. Captures Ctrl-Space, Ctrl-1…9, and Ctrl-G (when panel is open
/// the panel itself handles Ctrl-G; the global tap also routes it to a callback so we keep
/// behavior consistent).
@MainActor
final class GlobalHotkeyManager {
    private let store: VaultStore
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    var onTogglePanel: (() -> Void)?
    var onOpenSlot: ((Int) -> Void)?
    var onCycleGroup: (() -> Void)?

    init(store: VaultStore) {
        self.store = store
    }

    func start() {
        guard eventTap == nil else { return }
        let mask = (1 << CGEventType.keyDown.rawValue)
        let unmanaged = Unmanaged.passUnretained(self)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let mgr = Unmanaged<GlobalHotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
                if type == .keyDown {
                    if MainActor.assumeIsolated({ mgr.handle(event: event) }) {
                        return nil  // consume
                    }
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: unmanaged.toOpaque()
        ) else {
            NSLog("Vault: failed to create event tap. Grant Accessibility permission in System Settings → Privacy & Security → Accessibility.")
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.eventTap = tap
        self.runLoopSource = source
    }

    func stop() {
        if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    /// Returns true if event was consumed.
    fileprivate func handle(event: CGEvent) -> Bool {
        let flags = event.flags
        let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let ctrl = flags.contains(.maskControl)
        let cmd = flags.contains(.maskCommand)
        let alt = flags.contains(.maskAlternate)
        let shift = flags.contains(.maskShift)

        // Only Ctrl-only chords
        guard ctrl, !cmd, !alt, !shift else { return false }

        // Ctrl-Space (keycode 49)
        if keyCode == kVK_Space {
            onTogglePanel?()
            return true
        }
        // Ctrl-G (keycode 5) — cycle group
        if keyCode == kVK_ANSI_G {
            store.cycleGroup()
            onCycleGroup?()
            return true
        }
        // Ctrl-1…9
        if let n = digit(forKeyCode: keyCode) {
            onOpenSlot?(n)
            return true
        }
        return false
    }

    private func digit(forKeyCode k: Int) -> Int? {
        switch k {
        case kVK_ANSI_1: return 1
        case kVK_ANSI_2: return 2
        case kVK_ANSI_3: return 3
        case kVK_ANSI_4: return 4
        case kVK_ANSI_5: return 5
        case kVK_ANSI_6: return 6
        case kVK_ANSI_7: return 7
        case kVK_ANSI_8: return 8
        case kVK_ANSI_9: return 9
        default: return nil
        }
    }
}
