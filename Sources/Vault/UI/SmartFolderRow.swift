import SwiftUI
import AppKit

struct SmartFolderRow: View {
    let folder: SmartFolder
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @Environment(\.vaultAccent) private var accent: Color
    @State private var hovered = false
    @State private var matched: [URL] = []

    var isOpen: Bool { ui.expandedSmart.contains(folder.id) }
    private var rowH: CGFloat { store.config.settings.density.rowHeight }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                SmartIcon.tile(for: folder.rule)

                VStack(alignment: .leading, spacing: 1) {
                    Text(folder.name)
                        .font(VaultFont.rowTitle)
                        .foregroundColor(VaultColor.text1)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(VaultFont.rowSubtitle)
                        .foregroundColor(VaultColor.text2)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                AutoBadge()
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
            .onHover { h in withAnimation(.easeInOut(duration: 0.1)) { hovered = h } }
            .onTapGesture { toggle() }
            .contextMenu {
                Button("Remove smart folder", role: .destructive) {
                    store.removeSmartFolder(id: folder.id)
                }
            }

            if isOpen {
                VStack(spacing: 0) {
                    if matched.isEmpty {
                        Text("No matches")
                            .font(VaultFont.rowSubtitle)
                            .foregroundColor(VaultColor.text3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(matched, id: \.self) { url in
                            SmartChildRow(url: url)
                        }
                    }
                }
                .padding(.leading, 14)
                .onAppear { matched = SmartFolderEvaluator.matches(folder, store: store) }
            }
        }
    }

    private var subtitle: String {
        let count = SmartFolderEvaluator.matches(folder, store: store).count
        return "\(count) \(count == 1 ? "file" : "files")"
    }

    private func toggle() {
        if isOpen { ui.expandedSmart.remove(folder.id) }
        else { ui.expandedSmart.insert(folder.id) }
    }
}

private struct SmartChildRow: View {
    let url: URL
    @State private var hovered = false
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @Environment(\.vaultAccent) private var accent: Color

    private var rowH: CGFloat { max(32, store.config.settings.density.rowHeight - 8) }
    private var isSelected: Bool { ui.isSelected(url.path) }

    var body: some View {
        HStack(spacing: 10) {
            RowFileTile(url: url, size: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(url.lastPathComponent)
                    .font(.system(size: 12.5))
                    .foregroundColor(VaultColor.text1)
                    .lineLimit(1)
                Text(displayDir)
                    .font(VaultFont.rowSubtitle)
                    .foregroundColor(VaultColor.text2)
                    .lineLimit(1)
                    .truncationMode(.middle)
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
            store.recordOpen(path: url.path)
            ui.clearSelection()
            AppDelegate.shared?.panelController?.close()
        }
        .onTapGesture(count: 1) {
            if (NSApp.currentEvent?.modifierFlags ?? []).intersection(.deviceIndependentFlagsMask).contains(.command) {
                ui.toggleSelection(url.path)
            } else {
                ui.replaceSelection(with: [url.path])
            }
        }
        .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
    }

    private var displayDir: String {
        let parent = url.deletingLastPathComponent().path
        let home = NSHomeDirectory()
        if parent.hasPrefix(home) { return "~" + parent.dropFirst(home.count) }
        return parent
    }
}

// MARK: - Evaluator (unchanged behavior)

@MainActor
enum SmartFolderEvaluator {
    static func matches(_ folder: SmartFolder, store: VaultStore) -> [URL] {
        switch folder.rule {
        case .modifiedWithin(let hours):
            return scanHomeDocs(modifiedWithinHours: hours)
        case .modifiedInDownloads(let hours):
            return scanDirectory(downloads(), modifiedWithinHours: hours)
        case .recentlyOpened:
            return store.config.frecent
                .sorted { $0.lastOpened > $1.lastOpened }
                .prefix(20)
                .map { URL(fileURLWithPath: $0.path) }
                .filter { FileManager.default.fileExists(atPath: $0.path) }
        case .inCurrentProject:
            return inferProjectFiles()
        case .largeInPinned(let mb):
            let bytes = Int64(mb) * 1024 * 1024
            return collectPinnedFiles(in: store).filter {
                let size = (try? FileManager.default.attributesOfItem(atPath: $0.path)[.size] as? Int64) ?? 0
                return size >= bytes
            }
        case .nameContains(let s):
            return collectPinnedFiles(in: store).filter {
                $0.lastPathComponent.localizedCaseInsensitiveContains(s)
            }
        case .extensionIs(let s):
            return collectPinnedFiles(in: store).filter {
                $0.pathExtension.lowercased() == s.lowercased()
            }
        case .sizeOver(let mb):
            let bytes = Int64(mb) * 1024 * 1024
            return collectPinnedFiles(in: store).filter {
                let size = (try? FileManager.default.attributesOfItem(atPath: $0.path)[.size] as? Int64) ?? 0
                return size >= bytes
            }
        case .pathContains(let s):
            return collectPinnedFiles(in: store).filter {
                $0.path.localizedCaseInsensitiveContains(s)
            }
        }
    }

    static func downloads() -> URL {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory() + "/Downloads")
    }

    static func scanDirectory(_ dir: URL, modifiedWithinHours hours: Int) -> [URL] {
        let cutoff = Date().addingTimeInterval(-Double(hours) * 3600)
        let fm = FileManager.default
        let urls = (try? fm.contentsOfDirectory(at: dir,
                                                includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
                                                options: [.skipsHiddenFiles])) ?? []
        return urls.compactMap { url -> URL? in
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isDir { return nil }
            let mod = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return mod >= cutoff ? url : nil
        }.sorted { (a, b) in
            let ma = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let mb = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return ma > mb
        }
    }

    static func scanHomeDocs(modifiedWithinHours hours: Int) -> [URL] {
        let dirs: [URL] = [
            FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
            FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first,
            FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first,
        ].compactMap { $0 }

        return dirs.flatMap { scanDirectory($0, modifiedWithinHours: hours) }
            .sorted { (a, b) in
                let ma = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let mb = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return ma > mb
            }
            .prefix(50).map { $0 }
    }

    static func inferProjectFiles() -> [URL] {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let bundleURL = app.bundleURL else { return [] }
        _ = bundleURL
        return []
    }

    static func collectPinnedFiles(in store: VaultStore) -> [URL] {
        guard let g = store.activeGroup else { return [] }
        let files = g.pinnedFiles.map { URL(fileURLWithPath: $0.path) }
        let folderFiles: [URL] = g.pinnedFolders.flatMap { folder -> [URL] in
            (try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: folder.path),
                                                          includingPropertiesForKeys: nil,
                                                          options: [.skipsHiddenFiles])) ?? []
        }
        return files + folderFiles
    }
}
