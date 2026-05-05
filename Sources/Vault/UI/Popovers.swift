import SwiftUI

struct AssignSlotPopover: View {
    let item: PinnedItem
    let close: () -> Void
    @EnvironmentObject var store: VaultStore

    var body: some View {
        VStack(spacing: 12) {
            Text("Assign hotkey")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(VaultColor.text1)
            Text(item.name)
                .font(.system(size: 11))
                .foregroundColor(VaultColor.text2)
                .lineLimit(1)

            let usage = slotUsage()
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(70), spacing: 6), count: 3), spacing: 6) {
                ForEach(1...9, id: \.self) { n in
                    let occupant = usage[n]
                    let isMine = (occupant?.id == item.id)
                    Button {
                        if isMine {
                            store.assignSlot(itemID: item.id, slot: nil)
                        } else {
                            store.assignSlot(itemID: item.id, slot: n)
                        }
                        close()
                    } label: {
                        VStack(spacing: 2) {
                            Text("⌃\(n)")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(isMine ? VaultColor.accent : VaultColor.text1)
                            Text(occupant?.name ?? "Empty")
                                .font(.system(size: 9))
                                .foregroundColor(occupant == nil ? VaultColor.text3 : VaultColor.text2)
                                .lineLimit(1)
                        }
                        .frame(width: 70, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .fill(isMine ? VaultColor.selectionWash : Color.white.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(isMine ? VaultColor.hairline : Color.white.opacity(0.08), lineWidth: 0.5)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack {
                Spacer()
                Button("Done", action: close).keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 260)
    }

    private func slotUsage() -> [Int: PinnedItem] {
        guard let g = store.activeGroup else { return [:] }
        var map: [Int: PinnedItem] = [:]
        for p in g.pinnedFiles { if let s = p.slot { map[s] = p } }
        for p in g.pinnedFolders { if let s = p.slot { map[s] = p } }
        return map
    }
}

struct MoveToGroupPopover: View {
    let item: PinnedItem
    let close: () -> Void
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState

    var body: some View {
        VStack(spacing: 8) {
            Text("Move to group")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(VaultColor.text1)
            ForEach(store.config.groups) { g in
                if g.id != store.config.activeGroupID {
                    Button {
                        store.moveItem(itemID: item.id, toGroup: g.id)
                        ui.showToast(.init(key: nil, message: "Moved to \(g.name)"))
                        close()
                    } label: {
                        Text(g.name)
                            .font(.system(size: 12))
                            .foregroundColor(VaultColor.text1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.05)))
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                Spacer()
                Button("Cancel", action: close)
            }
        }
        .padding(16)
        .frame(width: 220)
    }
}

struct AddSmartFolderSheet: View {
    let close: () -> Void
    @EnvironmentObject var store: VaultStore

    @State private var name: String = ""
    @State private var ruleType: RuleType = .modifiedWithin
    @State private var hours: String = "24"
    @State private var stringValue: String = ""
    @State private var sizeMB: String = "50"

    enum RuleType: String, CaseIterable, Identifiable {
        case modifiedWithin = "Modified within"
        case nameContains = "Name contains"
        case extensionIs = "Extension is"
        case sizeOver = "Size over (MB)"
        case pathContains = "Path contains"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add smart folder")
                .font(.system(size: 14, weight: .semibold))

            HStack {
                Text("Name").frame(width: 80, alignment: .leading)
                TextField("e.g. Today's PDFs", text: $name).textFieldStyle(.roundedBorder)
            }

            HStack {
                Text("Rule").frame(width: 80, alignment: .leading)
                Picker("", selection: $ruleType) {
                    ForEach(RuleType.allCases) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden()
            }

            HStack {
                Text("Value").frame(width: 80, alignment: .leading)
                switch ruleType {
                case .modifiedWithin:
                    TextField("Hours", text: $hours).textFieldStyle(.roundedBorder).frame(width: 80)
                    Text("hours")
                case .nameContains, .extensionIs, .pathContains:
                    TextField("Value", text: $stringValue).textFieldStyle(.roundedBorder)
                case .sizeOver:
                    TextField("MB", text: $sizeMB).textFieldStyle(.roundedBorder).frame(width: 80)
                    Text("megabytes")
                }
            }

            let preview = computePreviewCount()
            Text("Preview: \(preview) match\(preview == 1 ? "" : "es")")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            HStack {
                Spacer()
                Button("Cancel", action: close)
                Button("Add") {
                    if let sf = build() {
                        store.addSmartFolder(sf)
                    }
                    close()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 360)
    }

    private func build() -> SmartFolder? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let rule: SmartRule
        switch ruleType {
        case .modifiedWithin:
            rule = .modifiedWithin(hours: Int(hours) ?? 24)
        case .nameContains:
            rule = .nameContains(stringValue)
        case .extensionIs:
            rule = .extensionIs(stringValue)
        case .sizeOver:
            rule = .sizeOver(megabytes: Int(sizeMB) ?? 50)
        case .pathContains:
            rule = .pathContains(stringValue)
        }
        return SmartFolder(name: trimmed, rule: rule)
    }

    private func computePreviewCount() -> Int {
        guard let sf = build() else { return 0 }
        return SmartFolderEvaluator.matches(sf, store: store).count
    }
}
