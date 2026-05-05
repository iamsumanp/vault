import Cocoa
import SwiftUI

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    let panel: VaultNSPanel
    var nsPanel: VaultNSPanel { panel }
    private let store: VaultStore
    private var hostingView: AutosizingHostingView<AnyView>?
    private var resignObserver: Any?

    var isVisible: Bool { panel.isVisible }

    init(store: VaultStore) {
        self.store = store

        let width = CGFloat(store.config.settings.panelWidth)
        let height = VaultMetric.panelHeight

        self.panel = VaultNSPanel(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        super.init()

        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.delegate = self

        let root = AnyView(
            RootPanelView(close: { [weak self] in self?.close() })
                .environmentObject(store)
        )
        let hv = AutosizingHostingView(rootView: root)
        hv.onLayout = { [weak self] size in self?.adjustToContent(size) }
        hv.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView(frame: panel.contentView!.bounds)
        container.autoresizingMask = [.width, .height]
        container.addSubview(hv)
        NSLayoutConstraint.activate([
            hv.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hv.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            hv.topAnchor.constraint(equalTo: container.topAnchor),
            hv.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        panel.contentView = container
        self.hostingView = hv
    }

    func open(below statusButton: NSStatusBarButton) {
        positionPanel(below: statusButton)
        prepareForOpenAnimation()
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        animateOpen()
        installResignWatch()
    }

    func close() {
        guard panel.isVisible else { return }
        if let obs = resignObserver {
            NotificationCenter.default.removeObserver(obs)
            resignObserver = nil
        }
        animateClose { [weak self] in
            self?.panel.orderOut(nil)
            AppDelegate.shared?.statusController?.setActive(false)
        }
    }

    // MARK: - Auto-size to content

    private func adjustToContent(_ size: CGSize) {
        // Clamp the panel height to visible-screen extent so we never grow off-screen.
        let screenH = NSScreen.main?.visibleFrame.height ?? 800
        let maxH = min(VaultMetric.panelHeight, screenH - 60)
        let newH = max(120, min(size.height, maxH))
        if abs(panel.frame.height - newH) < 0.5 { return }

        // Keep the top edge anchored under the menu bar.
        let topY = panel.frame.origin.y + panel.frame.height
        let f = NSRect(x: panel.frame.origin.x, y: topY - newH, width: panel.frame.width, height: newH)
        panel.setFrame(f, display: true, animate: false)
    }

    // MARK: - Position

    private func positionPanel(below button: NSStatusBarButton) {
        guard let buttonWindow = button.window else { return }
        let buttonFrame = buttonWindow.frame
        let panelWidth = panel.frame.width
        let panelHeight = panel.frame.height
        // Align right edge of panel to right edge of button
        let x = buttonFrame.maxX - panelWidth
        let y = buttonFrame.minY - panelHeight - 4
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    // MARK: - Animations

    private func prepareForOpenAnimation() {
        panel.alphaValue = 0
        panel.contentView?.layer?.opacity = 0
    }

    private func animateOpen() {
        guard let layer = panel.contentView?.layer else { return }
        layer.transform = CATransform3DMakeScale(0.97, 0.97, 1)
        layer.position.y -= 6

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }, completionHandler: nil)

        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 0.97
        scale.toValue = 1.0
        scale.duration = 0.15
        scale.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(scale, forKey: "openScale")
        layer.transform = CATransform3DIdentity

        let move = CABasicAnimation(keyPath: "position.y")
        move.fromValue = layer.position.y
        move.toValue = layer.position.y + 6
        move.duration = 0.15
        move.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(move, forKey: "openMove")
        layer.position.y += 6

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        fade.duration = 0.15
        layer.add(fade, forKey: "openFade")
        layer.opacity = 1
    }

    private func animateClose(completion: @escaping () -> Void) {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.10
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: completion)
    }

    // MARK: - Resign watch

    private func installResignWatch() {
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.shouldStayOpenAfterResign() { return }
                self.close()
            }
        }
    }

    /// Don't auto-close when key transferred to one of our own children
    /// (a sheet, popover, file picker, or alert opened from within the panel).
    private func shouldStayOpenAfterResign() -> Bool {
        if panel.attachedSheet != nil { return true }

        guard let newKey = NSApp.keyWindow, newKey !== panel else { return false }

        // Walk up the parent / sheetParent chain — if we hit our panel, the
        // new key window is owned by us and we should remain visible.
        var w: NSWindow? = newKey
        var hops = 0
        while let cur = w, hops < 8 {
            if cur === panel { return true }
            w = cur.parent ?? cur.sheetParent
            hops += 1
        }

        // Modal alerts (NSAlert.runModal) make NSApp.modalWindow non-nil while
        // running. Keep the panel up so the user returns to it after dismiss.
        if NSApp.modalWindow != nil { return true }

        return false
    }

    // MARK: - NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        // backup path; primary handled by observer
    }
}

// Custom NSPanel that can become key (so search field accepts focus) but doesn't activate the app.
final class VaultNSPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override var acceptsFirstResponder: Bool { true }

    var onSelectAll: (() -> Void)?
    var onArrowUp: (() -> Void)?
    var onArrowDown: (() -> Void)?
    var onEnter: (() -> Void)?
    var onCmdEnter: (() -> Void)?
    /// Returns true if the panel-level handler consumed the press.
    var onEscape: (() -> Bool)?

    override func cancelOperation(_ sender: Any?) {
        if let onEscape, onEscape() { return }
        AppDelegate.shared?.panelController?.close()
    }

    /// Intercept keys ahead of the responder chain. Without overriding
    /// `sendEvent`, arrow keys would move the search field's text caret
    /// instead of navigating result rows.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, handleHotkey(event) { return }
        super.sendEvent(event)
    }

    private func handleHotkey(_ event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let chars = event.charactersIgnoringModifiers ?? ""

        // ⌘A — only when no text field is focused, so search field gets to
        // select-all of its own contents normally.
        if mods.contains(.command), chars == "a" {
            if firstResponder is NSText { return false }
            onSelectAll?()
            return true
        }

        switch chars {
        case "\u{F700}":  // ↑
            onArrowUp?()
            return true
        case "\u{F701}":  // ↓
            onArrowDown?()
            return true
        case "\r", "\u{3}":  // ↵ / Enter
            if mods.contains(.command) {
                onCmdEnter?()
            } else {
                // If user is mid-edit in the search field, leave Return alone
                // (so future onSubmit hooks etc. still fire).
                if firstResponder is NSText { return false }
                onEnter?()
            }
            return true
        default:
            return false
        }
    }
}

// MARK: - Hosting view that pings out its fittingSize on every layout pass.
// We must defer the report to the next run-loop tick — resizing the window
// during a layout pass triggers a recursive Auto Layout update and AppKit
// eventually throws ("more Update Constraints passes than there are views").

final class AutosizingHostingView<Content: View>: NSHostingView<Content> {
    var onLayout: ((CGSize) -> Void)?
    private var lastReported: CGSize = .zero

    override func layout() {
        super.layout()
        let size = fittingSize
        guard size.height > 0,
              abs(size.height - lastReported.height) > 0.5 ||
              abs(size.width - lastReported.width) > 0.5
        else { return }
        lastReported = size
        DispatchQueue.main.async { [weak self] in
            self?.onLayout?(size)
        }
    }
}
