import SwiftUI
import AppKit

struct SearchRow: View {
    @Binding var text: String
    let close: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(VaultColor.text2)

            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text("Search files & folders…")
                        .font(VaultFont.body)
                        .foregroundColor(VaultColor.text3)
                }
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(VaultFont.body)
                    .foregroundColor(VaultColor.text1)
                    .focused($focused)
            }

            KbdChip(text: "esc")
                .onTapGesture { close() }
                .pointerOnHover()
        }
        .padding(.horizontal, 12)
        .frame(height: VaultMetric.zoneSearchHeight)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill(VaultColor.fieldFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9)
                .stroke(VaultColor.hairline, lineWidth: 1)
        )
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { focused = true }
        }
    }
}
