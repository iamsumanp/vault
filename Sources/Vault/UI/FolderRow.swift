import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Pinned folder row

struct FolderRow: View {
    let item: PinnedItem
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @Environment(\.vaultAccent) private var accent: Color
    @State private var hovered = false
    @State private var isDropTarget = false

    var isOpen: Bool { ui.expandedFolders.contains(item.id) }
    var fileExists: Bool { FileManager.default.fileExists(atPath: item.path) }
    private var rowH: CGFloat { store.config.settings.density.rowHeight }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                RowGradientTile(glyph: "folder.fill", gradient: VaultGradient.accent)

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
                    }
                    Text(subtitle)
                        .font(VaultFont.rowSubtitle)
                        .foregroundColor(VaultColor.text2)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 4)

                if let s = item.slot {
                    KbdChip(text: "⌃\(s)", accented: hovered)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(VaultColor.text3)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .animation(.easeInOut(duration: 0.15), value: isOpen)
            }
            .padding(.horizontal, 14)
            .frame(height: rowH)
            .opacity(fileExists ? 1.0 : 0.4)
            .background(
                ZStack(alignment: .top) {
                    if isDropTarget {
                        Rectangle().fill(accent).frame(height: 2)
                    }
                    hovered ? accent.opacity(0.08) : Color.clear
                }
            )
            .contentShape(Rectangle())
            .onHover { h in withAnimation(.easeInOut(duration: 0.1)) { hovered = h } }
            .onTapGesture(count: 2) {
                if fileExists { NSWorkspace.shared.open(item.url) }
            }
            .onTapGesture(count: 1) { toggle() }
            .contextMenu { menu }
            .onDrag { makeRowItemProvider(item: item) }
            .onDrop(of: [.vaultItemID], isTargeted: $isDropTarget) { providers in
                handleReorderDrop(providers: providers, before: item.id)
            }

            if isOpen {
                NestedFolderChildren(folderURL: item.url, depth: 1)
                    .transition(.opacity)
            }
        }
    }

    private var subtitle: String {
        let count = (try? FileManager.default.contentsOfDirectory(atPath: item.path))?.count ?? 0
        return "\(item.displayDir) · \(count) item\(count == 1 ? "" : "s")"
    }

    @ViewBuilder
    private var menu: some View {
        Button("Open in Finder") { NSWorkspace.shared.open(item.url) }
        Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
        Button("Copy path") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(item.path, forType: .string)
        }
        Divider()
        Button("Assign hotkey…") { ui.assignTarget = item }
        Button("Move to group…") { ui.moveTarget = item }
        Divider()
        Button("Remove from Vault", role: .destructive) {
            store.removePinned(itemID: item.id)
        }
    }

    private func toggle() {
        if isOpen { ui.expandedFolders.remove(item.id) }
        else { ui.expandedFolders.insert(item.id) }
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

// MARK: - Browse row — ephemeral folder entries (Home/Desktop/etc.) that are
// always available regardless of what the user has pinned. Same expand-inline
// behaviour as a pinned folder, but no slot, no drag-reorder, no remove.

struct BrowseFolderRow: View {
    let url: URL
    let label: String
    let glyph: String
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @Environment(\.vaultAccent) private var accent: Color
    @State private var hovered = false

    private var rowH: CGFloat { store.config.settings.density.rowHeight }
    private var key: String { "browse:" + url.path }
    private var isOpen: Bool { ui.expandedFolders.contains(key) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                RowGradientTile(glyph: glyph, gradient: VaultGradient.accent)

                VStack(alignment: .leading, spacing: 1) {
                    Text(label)
                        .font(VaultFont.rowTitle)
                        .foregroundColor(VaultColor.text1)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(VaultFont.rowSubtitle)
                        .foregroundColor(VaultColor.text2)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11))
                    .foregroundColor(VaultColor.text3)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .animation(.easeInOut(duration: 0.15), value: isOpen)
            }
            .padding(.horizontal, 14)
            .frame(height: rowH)
            .background(hovered ? accent.opacity(0.08) : Color.clear)
            .contentShape(Rectangle())
            .onHover { h in hovered = h }
            .onTapGesture(count: 2) { NSWorkspace.shared.open(url) }
            .onTapGesture(count: 1) { toggle() }
            .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
            .contextMenu {
                Button("Open in Finder") { NSWorkspace.shared.open(url) }
                Button("Reveal") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                Button("Pin to current group") {
                    store.addPinnedFolder(path: url.path)
                    ui.showToast(.init(key: nil, message: "Pinned: \(label)"))
                }
            }

            if isOpen {
                NestedFolderChildren(folderURL: url, depth: 1)
                    .transition(.opacity)
            }
        }
    }

    private var subtitle: String {
        let count = (try? FileManager.default.contentsOfDirectory(atPath: url.path))?.count ?? 0
        return "\(count) item\(count == 1 ? "" : "s")"
    }

    private func toggle() {
        if isOpen { ui.expandedFolders.remove(key) }
        else { ui.expandedFolders.insert(key) }
    }
}

// MARK: - Recursive nested children

struct NestedFolderChildren: View {
    let folderURL: URL
    let depth: Int
    private let maxDepth = 5
    @State private var children: [URL] = []

    var body: some View {
        VStack(spacing: 0) {
            ForEach(children, id: \.self) { url in
                NestedEntryRow(url: url, depth: depth, maxDepth: maxDepth)
            }
        }
        .padding(.leading, CGFloat(min(depth, maxDepth)) * 14)
        .onAppear { loadChildren() }
    }

    private func loadChildren() {
        let fm = FileManager.default
        let raw = (try? fm.contentsOfDirectory(at: folderURL,
                                               includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
                                               options: [.skipsHiddenFiles])) ?? []
        let sorted = raw.sorted { lhs, rhs in
            let lDir = (try? lhs.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            let rDir = (try? rhs.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if lDir != rDir { return lDir }
            return lhs.lastPathComponent.localizedCaseInsensitiveCompare(rhs.lastPathComponent) == .orderedAscending
        }
        children = sorted.count > 100 ? Array(sorted.prefix(100)) : sorted
    }
}

private struct NestedEntryRow: View {
    let url: URL
    let depth: Int
    let maxDepth: Int

    @State private var hovered = false
    @State private var open = false
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @Environment(\.vaultAccent) private var accent: Color

    var isDir: Bool {
        var b: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &b)
        return b.boolValue
    }

    private var isSelected: Bool { !isDir && ui.isSelected(url.path) }
    private var rowH: CGFloat { max(32, store.config.settings.density.rowHeight - 8) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if isDir {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(VaultColor.text3)
                        .rotationEffect(.degrees(open ? 90 : 0))
                        .animation(.easeInOut(duration: 0.12), value: open)
                        .frame(width: 8)
                } else {
                    Spacer().frame(width: 8)
                }

                if isDir {
                    RowGradientTile(glyph: "folder.fill", gradient: VaultGradient.accent, size: 22)
                } else {
                    RowFileTile(url: url, size: 22)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(url.lastPathComponent + (isDir ? "/" : ""))
                        .font(.system(size: 12.5))
                        .foregroundColor(VaultColor.text1)
                        .lineLimit(1)
                    Text(metaLine)
                        .font(VaultFont.rowSubtitle)
                        .foregroundColor(VaultColor.text2)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
            }
            .padding(.horizontal, 14)
            .frame(height: rowH)
            .background(
                isSelected ? accent.opacity(0.12) :
                (hovered ? accent.opacity(0.08) : Color.clear)
            )
            .contentShape(Rectangle())
            .onHover { h in hovered = h }
            .onTapGesture(count: 2) {
                NSWorkspace.shared.open(url)
                if !isDir {
                    store.recordOpen(path: url.path)
                    ui.clearSelection()
                    AppDelegate.shared?.panelController?.close()
                }
            }
            .onTapGesture(count: 1) {
                if isDir {
                    // Folders still expand inline on single click (or open if at max depth).
                    if depth >= maxDepth {
                        NSWorkspace.shared.open(url)
                    } else {
                        open.toggle()
                    }
                } else {
                    // Files: single click selects.
                    if (NSApp.currentEvent?.modifierFlags ?? []).intersection(.deviceIndependentFlagsMask).contains(.command) {
                        ui.toggleSelection(url.path)
                    } else {
                        ui.replaceSelection(with: [url.path])
                    }
                }
            }
            .contextMenu {
                Button(isDir ? "Open in Finder" : "Open") { NSWorkspace.shared.open(url) }
                Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                Button("Copy path") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(url.path, forType: .string)
                }
            }
            .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }

            if isDir && open && depth < maxDepth {
                NestedFolderChildren(folderURL: url, depth: depth + 1)
                    .transition(.opacity)
            }
        }
    }

    private var metaLine: String {
        if isDir {
            let count = (try? FileManager.default.contentsOfDirectory(atPath: url.path))?.count ?? 0
            return "\(count) items"
        }
        if let t = fileTime(url.path) { return timeAgo(t) }
        return ""
    }
}
