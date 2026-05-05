import SwiftUI

struct GroupTabBar: View {
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @State private var newGroupName: String = ""

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(store.config.groups) { g in
                        TabButton(group: g, isActive: g.id == store.config.activeGroupID) {
                            store.setActiveGroup(id: g.id)
                            ui.expandedFolders.removeAll()
                            ui.expandedSmart.removeAll()
                        }
                    }
                }
                .padding(.horizontal, VaultMetric.outerInset)
            }
            Spacer(minLength: 0)
            Button {
                ui.addingGroup = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(VaultColor.text3)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .pointerOnHover()
            .padding(.trailing, VaultMetric.outerInset - 4)
            .popover(isPresented: $ui.addingGroup, arrowEdge: .bottom) {
                AddGroupPopover(name: $newGroupName) {
                    let trimmed = newGroupName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        store.addGroup(named: trimmed)
                        ui.showToast(.init(key: nil, message: "Group added: \(trimmed)"))
                    }
                    newGroupName = ""
                    ui.addingGroup = false
                }
            }
        }
    }
}

private struct TabButton: View {
    let group: VaultGroup
    let isActive: Bool
    let onTap: () -> Void
    @Environment(\.vaultAccent) private var accent: Color

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 0) {
                Text(group.name)
                    .font(VaultFont.tabLabel)
                    .foregroundColor(isActive ? VaultColor.text1 : VaultColor.text2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 8)
                Rectangle()
                    .fill(isActive ? accent : Color.clear)
                    .frame(height: 2)
            }
        }
        .buttonStyle(.plain)
        .pointerOnHover()
    }
}

struct AddGroupPopover: View {
    @Binding var name: String
    let onSubmit: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            Text("New group").font(.system(size: 11, weight: .medium)).foregroundColor(VaultColor.text1)
            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
                .frame(width: 180)
                .focused($focused)
                .onSubmit(onSubmit)
            HStack {
                Button("Add", action: onSubmit).keyboardShortcut(.defaultAction)
            }
        }
        .padding(12)
        .onAppear { focused = true }
    }
}
