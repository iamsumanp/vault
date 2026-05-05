import SwiftUI

struct ToastView: View {
    let toast: ToastMessage

    var body: some View {
        HStack(spacing: 8) {
            if let key = toast.key {
                KbdChip(text: key, accented: true)
            }
            Text(toast.message)
                .font(VaultFont.body)
                .foregroundColor(VaultColor.text1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(VaultColor.surface)
        )
        .overlay(Capsule().stroke(VaultColor.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        .id(toast.id)
        .transition(.opacity)
    }
}

struct DropOverlay: View {
    @Environment(\.vaultAccent) private var accent: Color

    var body: some View {
        ZStack {
            accent.opacity(0.12)
            Text("Drop to pin")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(accent)
        }
        .overlay(
            RoundedRectangle(cornerRadius: VaultMetric.panelCornerRadius)
                .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .foregroundColor(accent.opacity(0.7))
                .padding(2)
        )
    }
}
