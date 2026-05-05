import SwiftUI
import AppKit

// MARK: - Color tokens (light + dark via NSColor dynamic provider)

private func dyn(_ light: NSColor, _ dark: NSColor) -> Color {
    Color(nsColor: NSColor(name: nil) { app in
        app.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
    })
}

private func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> NSColor {
    NSColor(srgbRed: r/255, green: g/255, blue: b/255, alpha: a)
}

private func gray(_ w: Double, _ a: Double) -> NSColor {
    NSColor(white: w, alpha: a)
}

enum VaultColor {
    /// Base panel surface, drawn over vibrancy.
    static let surface = dyn(rgba(252, 252, 252, 0.78),
                             rgba(28, 28, 32, 0.72))

    /// Text levels.
    static let text1 = dyn(gray(0, 0.88), gray(1, 0.92))
    static let text2 = dyn(gray(0, 0.55), gray(1, 0.55))
    static let text3 = dyn(gray(0, 0.38), gray(1, 0.38))

    /// 1px hairline border / divider.
    static let hairline = dyn(gray(0, 0.07), gray(1, 0.08))

    /// Inset-grouped block fill (very faint).
    static let blockFill = dyn(gray(0, 0.03), gray(1, 0.05))

    /// Field & chip fills (slightly heavier than block fill).
    static let fieldFill = dyn(gray(0, 0.04), gray(1, 0.06))
    static let chipFill = dyn(gray(0, 0.05), gray(1, 0.08))

    /// Outer panel border.
    static let panelBorder = dyn(gray(0, 0.06), gray(1, 0.08))

    /// Hover/selection wash (accent at 12%).
    static let selectionWash = Color.accentColor.opacity(0.12)
    static let hoverWash = Color.accentColor.opacity(0.08)

    /// Accent — derived from system accent. Views can override by applying
    /// `.tint(VaultAccent.resolve(settings))` higher up the tree, which makes
    /// `Color.accentColor` resolve to the user's choice for descendants.
    static let accent = Color.accentColor

    /// Status colors.
    static let greenDot = dyn(rgba(40, 167, 69, 1.0), rgba(52, 199, 89, 1.0))
    static let greenText = dyn(rgba(40, 167, 69, 1.0), rgba(52, 199, 89, 1.0))
    static let greenFill = dyn(rgba(40, 167, 69, 0.13), rgba(52, 199, 89, 0.13))
    static let danger = dyn(rgba(180, 50, 50, 1.0), rgba(240, 149, 149, 0.85))
}

// MARK: - Gradients used by row icon tiles

enum VaultGradient {
    static let accent = LinearGradient(
        colors: [Color.accentColor.opacity(0.95), Color.accentColor.opacity(0.7)],
        startPoint: .top, endPoint: .bottom
    )
    static let yellow = LinearGradient(
        colors: [Color(red: 1.0, green: 0.84, blue: 0.04),    // #FFD60A
                 Color(red: 0.88, green: 0.66, blue: 0.0)],   // #E0A800
        startPoint: .top, endPoint: .bottom
    )
    static let blue = LinearGradient(
        colors: [Color(red: 0.36, green: 0.71, blue: 1.0),    // #5DB4FF
                 Color(red: 0.18, green: 0.49, blue: 0.82)],  // #2E7ED1
        startPoint: .top, endPoint: .bottom
    )
    static let orange = LinearGradient(
        colors: [Color(red: 1.0, green: 0.60, blue: 0.36),    // #FF9A5D
                 Color(red: 0.85, green: 0.43, blue: 0.18)],  // #D96E2E
        startPoint: .top, endPoint: .bottom
    )
    static let neutral = LinearGradient(
        colors: [Color(white: 0.62), Color(white: 0.42)],
        startPoint: .top, endPoint: .bottom
    )
    static let purple = LinearGradient(
        colors: [Color(red: 0.69, green: 0.66, blue: 0.93),
                 Color(red: 0.50, green: 0.46, blue: 0.86)],
        startPoint: .top, endPoint: .bottom
    )
}

// MARK: - Accent resolution

enum VaultAccent {
    static func resolve(_ s: VaultSettings) -> Color {
        switch s.accent {
        case .system: return .accentColor
        case .indigo: return Color(red: 0.37, green: 0.36, blue: 0.90)
        case .blue:   return Color(red: 0.0, green: 0.48, blue: 1.0)
        case .pink:   return Color(red: 1.0, green: 0.18, blue: 0.33)
        case .orange: return Color(red: 1.0, green: 0.58, blue: 0.0)
        case .green:  return Color(red: 0.20, green: 0.78, blue: 0.35)
        case .mono:   return Color(white: 0.52)
        case .custom: return Color(hex: s.customAccentHex) ?? .accentColor
        }
    }
}

// Inject the user's chosen accent through the environment so custom-styled
// views (Rectangle/RoundedRectangle/etc.) can read it. SwiftUI's `.tint(_:)`
// only propagates to system controls, not to arbitrary `Color.accentColor`
// reads — so we use this for everything custom we paint.
private struct VaultAccentKey: EnvironmentKey {
    static let defaultValue: Color = .accentColor
}

extension EnvironmentValues {
    var vaultAccent: Color {
        get { self[VaultAccentKey.self] }
        set { self[VaultAccentKey.self] = newValue }
    }
}

extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(
            red:   Double((v >> 16) & 0xFF) / 255,
            green: Double((v >> 8)  & 0xFF) / 255,
            blue:  Double( v        & 0xFF) / 255
        )
    }

    func toHex() -> String {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .clear
        let r = Int((ns.redComponent   * 255).rounded())
        let g = Int((ns.greenComponent * 255).rounded())
        let b = Int((ns.blueComponent  * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

// MARK: - Density (compact / comfortable / spacious)

enum DensityMode: String, Codable, CaseIterable, Identifiable {
    case compact, comfortable, spacious
    var id: String { rawValue }
    var rowHeight: CGFloat {
        switch self {
        case .compact: return 36
        case .comfortable: return 44
        case .spacious: return 52
        }
    }
    var sectionSpacing: CGFloat {
        switch self {
        case .compact: return 10
        case .comfortable: return 14
        case .spacious: return 18
        }
    }
    var label: String {
        switch self {
        case .compact: return "Compact"
        case .comfortable: return "Comfortable"
        case .spacious: return "Spacious"
        }
    }
}

// MARK: - Metrics

enum VaultMetric {
    static let panelWidth: CGFloat = 380
    static let panelHeight: CGFloat = 720
    static let panelCornerRadius: CGFloat = 16

    static let outerInset: CGFloat = 14         // section block horizontal margin
    static let blockCornerRadius: CGFloat = 10
    static let rowIconTile: CGFloat = 28
    static let rowIconCornerRadius: CGFloat = 7

    static let zoneSearchHeight: CGFloat = 36
    static let zoneTabsHeight: CGFloat = 36
    static let zoneAppContextHeight: CGFloat = 30
    static let zoneFooterHeight: CGFloat = 34
}

// MARK: - Type scale (SF Pro Text)

enum VaultFont {
    static let spaceTitle = Font.system(size: 18, weight: .bold)        // 18 / 700
    static let rowTitle = Font.system(size: 13.5, weight: .medium)      // 13.5 / 500
    static let tabLabel = Font.system(size: 13, weight: .semibold)      // 13 / 600
    static let body = Font.system(size: 12)                             // 12
    static let rowSubtitle = Font.system(size: 11.5)                    // 11.5
    static let footerLabel = Font.system(size: 11.5)                    // 11.5
    static let sectionHeader = Font.system(size: 11, weight: .semibold) // 11 / 600 / +0.6 / uppercase
    static let chip = Font.system(size: 10.5, weight: .semibold)        // 10.5 / 600
    static let kbd = Font.system(size: 11, design: .monospaced)         // SF Mono 11
    static let kbdSmall = Font.system(size: 10.5, design: .monospaced)  // SF Mono 10.5
}
