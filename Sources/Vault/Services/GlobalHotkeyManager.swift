import Cocoa
import Carbon.HIToolbox

/// System-wide hotkeys via Carbon's `RegisterEventHotKey`. Unlike `CGEventTap`, this
/// does not require Accessibility permission and is unaffected by ad-hoc resigning.
/// Hotkey: ⌘⇧G toggles the panel.
@MainActor
final class GlobalHotkeyManager {
    private let store: VaultStore
    private var hotKeyRefs: [EventHotKeyRef] = []
    private var handlerRef: EventHandlerRef?

    var onTogglePanel: (() -> Void)?

    init(store: VaultStore) {
        self.store = store
    }

    func start() {
        guard handlerRef == nil else { return }
        installHandler()
        register(id: 1, keyCode: UInt32(kVK_ANSI_G), modifiers: UInt32(cmdKey | shiftKey))
    }

    func stop() {
        for ref in hotKeyRefs { UnregisterEventHotKey(ref) }
        hotKeyRefs.removeAll()
        if let h = handlerRef {
            RemoveEventHandler(h)
            handlerRef = nil
        }
    }

    private func register(id: UInt32, keyCode: UInt32, modifiers: UInt32) {
        var ref: EventHotKeyRef?
        let hkID = EventHotKeyID(signature: 0x56554c54 /* 'VULT' */, id: id)
        let status = RegisterEventHotKey(keyCode, modifiers, hkID,
                                         GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref {
            hotKeyRefs.append(ref)
        } else {
            NSLog("Vault: RegisterEventHotKey failed (id=\(id) code=\(keyCode) mods=\(modifiers) status=\(status))")
        }
    }

    private func installHandler() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, eventRef, refcon in
                guard let eventRef, let refcon else { return OSStatus(eventNotHandledErr) }
                var hkID = EventHotKeyID()
                let err = GetEventParameter(eventRef,
                                            EventParamName(kEventParamDirectObject),
                                            EventParamType(typeEventHotKeyID),
                                            nil,
                                            MemoryLayout<EventHotKeyID>.size,
                                            nil,
                                            &hkID)
                guard err == noErr else { return err }
                let mgr = Unmanaged<GlobalHotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
                MainActor.assumeIsolated { mgr.dispatch(id: hkID.id) }
                return noErr
            },
            1,
            &spec,
            userInfo,
            &handlerRef
        )
    }

    fileprivate func dispatch(id: UInt32) {
        if id == 1 { onTogglePanel?() }
    }
}
