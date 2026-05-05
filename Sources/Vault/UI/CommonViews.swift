import SwiftUI
import AppKit

// MARK: - Vibrancy

struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blendingMode
        v.state = .active
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

// MARK: - Pointer cursor on hover

struct PointerCursorOnHover: ViewModifier {
    func body(content: Content) -> some View {
        content.onHover { h in
            if h { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
    }
}

extension View {
    func pointerOnHover() -> some View { modifier(PointerCursorOnHover()) }

    /// Unified row backdrop for selectable rows. Selected rows get an inset
    /// rounded accent fill plus a leading accent bar (Finder / Mail style);
    /// hovered rows get a softer wash. Single source of truth so multi-select
    /// looks consistent across pinned files, frecent, browse, and search hits.
    func rowSelectionBackground(isSelected: Bool, isHovered: Bool, accent: Color) -> some View {
        background(RowSelectionBackground(isSelected: isSelected, isHovered: isHovered, accent: accent))
    }
}

struct RowSelectionBackground: View {
    let isSelected: Bool
    let isHovered: Bool
    let accent: Color

    var body: some View {
        ZStack(alignment: .leading) {
            if isSelected {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(accent.opacity(0.18))
                    .padding(.horizontal, 4)
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(accent)
                    .frame(width: 2.5)
                    .padding(.vertical, 4)
                    .padding(.leading, 4)
            } else if isHovered {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(accent.opacity(0.07))
                    .padding(.horizontal, 4)
            }
        }
        .animation(.easeInOut(duration: 0.12), value: isSelected)
        .animation(.easeInOut(duration: 0.10), value: isHovered)
    }
}

// MARK: - Section header (11 / 600 / +0.6 / uppercase / tertiary)

struct SectionHeader: View {
    let title: String
    var trailing: AnyView? = nil

    var body: some View {
        HStack(spacing: 0) {
            Text(title.uppercased())
                .font(VaultFont.sectionHeader)
                .tracking(0.6)
                .foregroundColor(VaultColor.text3)
            Spacer()
            trailing
        }
        .padding(.horizontal, VaultMetric.outerInset + 4)
        .padding(.bottom, 6)
    }
}

// MARK: - Inset-grouped section block (iOS Settings-style)

struct SectionBlock<Content: View>: View {
    let title: String
    var trailing: AnyView? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: title, trailing: trailing)
            VStack(spacing: 0) { content() }
                .background(
                    RoundedRectangle(cornerRadius: VaultMetric.blockCornerRadius)
                        .fill(VaultColor.blockFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: VaultMetric.blockCornerRadius)
                        .stroke(VaultColor.hairline, lineWidth: 1)
                )
                .padding(.horizontal, VaultMetric.outerInset)
        }
    }
}

// MARK: - Hairline divider used between rows inside a block

struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(VaultColor.hairline)
            .frame(height: 1)
            .padding(.leading, 14 + VaultMetric.rowIconTile + 9) // line up with title under the icon's right edge
    }
}

// MARK: - Row icon tile — vertical-gradient fill, white SF symbol

struct RowGradientTile: View {
    let glyph: String
    let gradient: LinearGradient
    var size: CGFloat = VaultMetric.rowIconTile

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: VaultMetric.rowIconCornerRadius)
                .fill(gradient)
            Image(systemName: glyph)
                .font(.system(size: size * 0.50, weight: .semibold))
                .foregroundColor(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.08), radius: 0.5, y: 0.5)
    }
}

/// File tile — uses the macOS system icon for the file type.
/// Falls back to a neutral gray gradient with `doc.fill` when the path
/// doesn't exist yet.
struct RowFileTile: View {
    let url: URL
    var size: CGFloat = VaultMetric.rowIconTile

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: VaultMetric.rowIconCornerRadius)
                .fill(VaultGradient.neutral)
            if FileManager.default.fileExists(atPath: url.path),
               let nsImage = ws_icon(for: url.path) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size - 4, height: size - 4)
            } else {
                Image(systemName: "doc.fill")
                    .font(.system(size: size * 0.5, weight: .semibold))
                    .foregroundColor(.white)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.08), radius: 0.5, y: 0.5)
    }

    private func ws_icon(for path: String) -> NSImage? {
        let img = NSWorkspace.shared.icon(forFile: path)
        img.size = NSSize(width: size, height: size)
        return img
    }
}

// MARK: - Smart-rule icon mapping

enum SmartIcon {
    static func tile(for rule: SmartRule) -> some View {
        switch rule {
        case .modifiedWithin:
            return AnyView(RowGradientTile(glyph: "pencil", gradient: VaultGradient.yellow))
        case .modifiedInDownloads:
            return AnyView(RowGradientTile(glyph: "arrow.down.to.line", gradient: VaultGradient.blue))
        case .recentlyOpened:
            return AnyView(RowGradientTile(glyph: "clock.fill", gradient: VaultGradient.orange))
        case .inCurrentProject:
            return AnyView(RowGradientTile(glyph: "folder.badge.gearshape", gradient: VaultGradient.purple))
        case .largeInPinned, .sizeOver:
            return AnyView(RowGradientTile(glyph: "externaldrive.fill", gradient: VaultGradient.neutral))
        case .nameContains, .extensionIs, .pathContains:
            return AnyView(RowGradientTile(glyph: "sparkles", gradient: VaultGradient.purple))
        }
    }
}

// MARK: - Keycap chip (SF Mono, faint fill)

struct KbdChip: View {
    let text: String
    var accented: Bool = false
    @Environment(\.vaultAccent) private var accent: Color

    var body: some View {
        Text(text)
            .font(VaultFont.kbd)
            .foregroundColor(accented ? .white : VaultColor.text2)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(accented ? AnyShapeStyle(accent) : AnyShapeStyle(VaultColor.chipFill))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .stroke(VaultColor.hairline, lineWidth: 0.5)
            )
    }
}

struct KbdChipSmall: View {
    let text: String
    var body: some View {
        Text(text)
            .font(VaultFont.kbdSmall)
            .foregroundColor(VaultColor.text2)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(VaultColor.chipFill)
            )
    }
}

// MARK: - "auto" badge

struct AutoBadge: View {
    var body: some View {
        Text("auto")
            .font(VaultFont.chip)
            .tracking(0.3)
            .foregroundColor(VaultColor.greenText)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4).fill(VaultColor.greenFill)
            )
    }
}

// MARK: - Hit-count chip (frecent score)

struct CountChip: View {
    let count: Int
    var body: some View {
        Text("\(count)×")
            .font(VaultFont.kbd)
            .foregroundColor(VaultColor.text2)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 5).fill(VaultColor.chipFill))
    }
}

// MARK: - Trailing chevron (›)

struct RowChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 11, weight: .regular))
            .foregroundColor(VaultColor.text3)
    }
}

// MARK: - Height preference key (used for auto-sizing the panel to content)

struct HeightPref: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Time helpers

func timeAgo(_ date: Date) -> String {
    let secs = max(0, Date().timeIntervalSince(date))
    if secs < 60 { return "just now" }
    if secs < 3600 { return "\(Int(secs/60))m ago" }
    if secs < 86_400 { return "\(Int(secs/3600))h ago" }
    let days = Int(secs/86_400)
    if days < 7 { return "\(days)d ago" }
    let f = DateFormatter(); f.dateStyle = .medium
    return f.string(from: date)
}

func fileTime(_ path: String) -> Date? {
    let attrs = try? FileManager.default.attributesOfItem(atPath: path)
    return attrs?[.modificationDate] as? Date ?? attrs?[.creationDate] as? Date
}
