import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Pinned file row

struct FileRow: View {
    let item: PinnedItem
    let onOpen: () -> Void
    @State private var hovered: Bool = false
    @State private var isDropTarget: Bool = false
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @Environment(\.vaultAccent) private var accent: Color

    var fileExists: Bool { FileManager.default.fileExists(atPath: item.path) }
    var isSelected: Bool { ui.isSelected(item.path) }
    private var rowH: CGFloat { store.config.settings.density.rowHeight }

    var body: some View {
        HStack(spacing: 10) {
            RowFileTile(url: item.url)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    if !fileExists {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(VaultColor.danger)
                    }
                    Text(item.name)
                        .font(VaultFont.rowTitle)
                        .foregroundColor(VaultColor.text1)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(item.path)
                }
                Text(subtitle)
                    .font(VaultFont.rowSubtitle)
                    .foregroundColor(VaultColor.text2)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 4)

            if let s = item.slot {
                KbdChip(text: "⌃\(s)", accented: isSelected)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: rowH)
        .opacity(fileExists ? 1.0 : 0.4)
        .contentShape(Rectangle())
        .background(
            ZStack(alignment: .top) {
                if isDropTarget {
                    Rectangle().fill(accent).frame(height: 2)
                }
                if isSelected {
                    accent.opacity(0.12)
                } else if hovered {
                    accent.opacity(0.08)
                }
            }
        )
        .onHover { h in withAnimation(.easeInOut(duration: 0.1)) { hovered = h } }
        // Double-click first so SwiftUI gives it priority.
        .onTapGesture(count: 2) {
            if fileExists {
                onOpen()
                ui.clearSelection()
            } else {
                showMissingFileAlert()
            }
        }
        .onTapGesture(count: 1) {
            if (NSApp.currentEvent?.modifierFlags ?? []).intersection(.deviceIndependentFlagsMask).contains(.command) {
                ui.toggleSelection(item.path)
            } else {
                ui.replaceSelection(with: [item.path])
            }
        }
        .contextMenu { rowMenu }
        .onDrag { makeRowItemProvider(item: item) }
        .onDrop(of: [.vaultItemID], isTargeted: $isDropTarget) { providers in
            handleReorderDrop(providers: providers, before: item.id)
        }
    }

    private var subtitle: String {
        var parts: [String] = [item.displayDir]
        if let t = fileTime(item.path) { parts.append(timeAgo(t)) }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var rowMenu: some View {
        Button("Open") { if fileExists { onOpen() } }
        Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
        Button("Copy path") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(item.path, forType: .string)
            ui.showToast(.init(key: nil, message: "Path copied"))
        }
        Divider()
        Button("Assign hotkey…") { ui.assignTarget = item }
        Button("Move to group…") { ui.moveTarget = item }
        Divider()
        Button("Remove from Vault", role: .destructive) {
            store.removePinned(itemID: item.id)
            ui.showToast(.init(key: nil, message: "Removed: \(item.name)"))
        }
    }

    private func showMissingFileAlert() {
        let alert = NSAlert()
        alert.messageText = "File not found"
        alert.informativeText = "\(item.name) no longer exists at \(item.path). Remove from Vault?"
        alert.addButton(withTitle: "Remove")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn {
            store.removePinned(itemID: item.id)
        }
    }

    private func handleReorderDrop(providers: [NSItemProvider], before targetID: String) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.vaultItemID.identifier) }) else {
            return false
        }
        provider.loadDataRepresentation(forTypeIdentifier: UTType.vaultItemID.identifier) { data, _ in
            guard let data, let sourceID = String(data: data, encoding: .utf8), sourceID != targetID else { return }
            Task { @MainActor in store.reorderInsert(sourceID: sourceID, before: targetID) }
        }
        return true
    }
}

// MARK: - Frecent row

struct FrecentRow: View {
    let entry: FrecentEntry
    let onOpen: () -> Void
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @Environment(\.vaultAccent) private var accent: Color
    @State private var hovered = false

    var url: URL { URL(fileURLWithPath: entry.path) }
    var isSelected: Bool { ui.isSelected(entry.path) }
    private var rowH: CGFloat { store.config.settings.density.rowHeight }

    var body: some View {
        HStack(spacing: 10) {
            RowFileTile(url: url)
            VStack(alignment: .leading, spacing: 1) {
                Text(url.lastPathComponent)
                    .font(VaultFont.rowTitle)
                    .foregroundColor(VaultColor.text1)
                    .lineLimit(1)
                Text(displayDir)
                    .font(VaultFont.rowSubtitle)
                    .foregroundColor(VaultColor.text2)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 4)
            if hovered {
                Button {
                    store.addPinnedFile(path: entry.path)
                    ui.showToast(.init(key: nil, message: "Pinned: \(url.lastPathComponent)"))
                } label: {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 11))
                        .foregroundColor(accent)
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 5).fill(VaultColor.chipFill))
                }
                .buttonStyle(.plain)
                .pointerOnHover()
                .help("Pin to current group")
                .transition(.opacity)
            }
            CountChip(count: entry.opens)
        }
        .padding(.horizontal, 14)
        .frame(height: rowH)
        .background(
            isSelected ? accent.opacity(0.12) :
            (hovered ? accent.opacity(0.08) : Color.clear)
        )
        .onHover { h in withAnimation(.easeInOut(duration: 0.1)) { hovered = h } }
        .onTapGesture(count: 2) {
            onOpen()
            ui.clearSelection()
        }
        .onTapGesture(count: 1) {
            if (NSApp.currentEvent?.modifierFlags ?? []).intersection(.deviceIndependentFlagsMask).contains(.command) {
                ui.toggleSelection(entry.path)
            } else {
                ui.replaceSelection(with: [entry.path])
            }
        }
        .onDrag {
            NSItemProvider(contentsOf: url) ?? NSItemProvider()
        }
    }

    private var displayDir: String {
        let parent = url.deletingLastPathComponent().path
        let home = NSHomeDirectory()
        if parent.hasPrefix(home) { return "~" + parent.dropFirst(home.count) }
        return parent
    }
}
