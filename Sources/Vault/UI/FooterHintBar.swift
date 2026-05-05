import SwiftUI

struct FooterHintBar: View {
    var body: some View {
        HStack(spacing: 14) {
            HintGroup(keys: ["↑", "↓"], label: "nav")
            HintDot()
            HintGroup(keys: ["↵"], label: "open")
            HintDot()
            HintGroup(keys: ["⌘↵"], label: "reveal")
            HintDot()
            HintGroup(keys: ["⌃G"], label: "groups")
            Spacer()
            Button {
                AppDelegate.shared?.showSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12))
                    .foregroundColor(VaultColor.text3)
            }
            .buttonStyle(.plain)
            .pointerOnHover()
        }
        .padding(.horizontal, VaultMetric.outerInset)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct HintGroup: View {
    let keys: [String]
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { k in KbdChipSmall(text: k) }
            Text(label)
                .font(VaultFont.footerLabel)
                .foregroundColor(VaultColor.text2)
        }
    }
}

private struct HintDot: View {
    var body: some View {
        Circle()
            .fill(VaultColor.text3)
            .frame(width: 2.5, height: 2.5)
    }
}
