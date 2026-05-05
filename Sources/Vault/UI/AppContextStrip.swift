import SwiftUI

struct AppContextStrip: View {
    @EnvironmentObject var store: VaultStore

    var body: some View {
        let on = store.config.settings.appContextEnabled
        HStack(spacing: 6) {
            Circle()
                .fill(VaultColor.greenDot)
                .frame(width: 6, height: 6)
            Text("App context")
                .font(VaultFont.body)
                .foregroundColor(VaultColor.text2)
            Text("·")
                .font(VaultFont.body)
                .foregroundColor(VaultColor.text3)
            Text(store.detectedAppName)
                .font(VaultFont.body)
                .foregroundColor(VaultColor.text1)
                .lineLimit(1)
            Spacer()
            Button(on ? "on" : "off") {
                store.updateSettings { $0.appContextEnabled.toggle() }
            }
            .buttonStyle(.plain)
            .font(VaultFont.body)
            .foregroundColor(on ? VaultColor.greenText : VaultColor.text3)
            .pointerOnHover()
        }
        .padding(.horizontal, VaultMetric.outerInset)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
