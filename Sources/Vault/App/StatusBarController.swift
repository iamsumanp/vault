import Cocoa
import Combine

@MainActor
final class StatusBarController {
    let statusItem: NSStatusItem
    private let store: VaultStore
    private let onClick: () -> Void
    private let onRightClick: () -> Void

    init(store: VaultStore, onClick: @escaping () -> Void, onRightClick: @escaping () -> Void) {
        self.store = store
        self.onClick = onClick
        self.onRightClick = onRightClick
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        configure()
    }

    var button: NSStatusBarButton? { statusItem.button }

    private func configure() {
        guard let button = statusItem.button else { return }

        let icon = StatusBarController.makeKeyholeIcon()
        icon.isTemplate = true       // macOS auto-tints to match menu bar appearance
        button.image = icon
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(statusBarButtonClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func statusBarButtonClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            onClick()
            return
        }
        if event.type == .rightMouseUp {
            onRightClick()
        } else {
            onClick()
        }
    }

    func refresh() { /* no-op — kept for AppDelegate compatibility */ }

    func setActive(_ active: Bool) {
        // NSStatusBarButton draws its own pressed/active highlight when its
        // associated panel is visible. Forcing it via `highlight(_:)` keeps the
        // visual state in sync with our custom panel open/close.
        statusItem.button?.highlight(active)
    }

    // MARK: - Custom keyhole template glyph (24 viewBox → drawn at 18pt).

    private static func makeKeyholeIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: true) { _ in
            let s: CGFloat = 18.0 / 24.0  // 24-unit viewBox → 18 image points

            // Outer rounded square — outline only.
            let outer = NSBezierPath(
                roundedRect: NSRect(x: 4 * s, y: 3.5 * s, width: 16 * s, height: 17 * s),
                xRadius: 3.5 * s,
                yRadius: 3.5 * s
            )
            outer.lineWidth = 1.7    // ~1.5 in 24-unit viewBox, bumped for 18pt legibility
            outer.stroke()

            // Filled keyhole circle.
            let r: CGFloat = 1.8 * s
            NSBezierPath(ovalIn: NSRect(
                x: 12 * s - r, y: 11 * s - r, width: r * 2, height: r * 2
            )).fill()

            // Tapered keyhole bar.
            let bar = NSBezierPath()
            bar.move(to: NSPoint(x: 12 * s, y: 12.5 * s))
            bar.line(to: NSPoint(x: 12 * s, y: 16 * s))
            bar.lineWidth = 2.2 * s
            bar.lineCapStyle = .round
            bar.stroke()

            return true
        }
        return image
    }
}
