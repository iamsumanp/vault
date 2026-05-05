import SwiftUI
import AppKit

struct BodyView: View {
    @ObservedObject var ui: PanelUIState
    let close: () -> Void
    @EnvironmentObject var store: VaultStore
    @Environment(\.vaultAccent) private var accent: Color
    @State private var contentHeight: CGFloat = 0

    /// Cap for the scrolling area. Total panel height = chrome + min(content, this).
    private let bodyMaxHeight: CGFloat = 580

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if ui.search.isEmpty {
                    if let g = store.activeGroup {
                        pinnedDropZone(g)
                        browseBlock
                        smartFoldersBlock(g)
                        frecentBlock
                    }
                } else {
                    SearchResultsView(query: ui.search, close: close)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 16)
            .background(
                GeometryReader { geo in
                    Color.clear.preference(key: HeightPref.self, value: geo.size.height)
                }
            )
        }
        .onPreferenceChange(HeightPref.self) { h in
            // Avoid jitter from sub-pixel changes.
            let next = min(h, bodyMaxHeight)
            if abs(next - contentHeight) > 0.5 { contentHeight = next }
        }
        .frame(height: max(60, contentHeight))
        .sheet(item: $ui.assignTarget) { item in
            AssignSlotPopover(item: item, close: { ui.assignTarget = nil })
                .environmentObject(store)
        }
        .sheet(item: $ui.moveTarget) { item in
            MoveToGroupPopover(item: item, close: { ui.moveTarget = nil })
                .environmentObject(store)
                .environmentObject(ui)
        }
        .sheet(isPresented: $ui.addingSmartFolder) {
            AddSmartFolderSheet(close: { ui.addingSmartFolder = false })
                .environmentObject(store)
        }
    }

    // MARK: - Sections

    /// Pinned files + Pinned folders wrapped as the *only* drop target on the
    /// panel. External file URLs dropped here are pinned; drags originating
    /// inside the panel are rejected via the `vaultPanelSource`/`vaultItemID`
    /// markers on `PanelDropDelegate.validateDrop`.
    @ViewBuilder
    private func pinnedDropZone(_ g: VaultGroup) -> some View {
        VStack(spacing: 16) {
            pinnedFilesBlock(g)
            pinnedFoldersBlock(g)
        }
        .overlay(
            Group {
                if ui.isDropTarget {
                    DropOverlay()
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
        )
        .onDrop(of: [.fileURL], delegate: PanelDropDelegate(ui: ui, store: store))
    }

    @ViewBuilder
    private func pinnedFilesBlock(_ g: VaultGroup) -> some View {
        if !g.pinnedFiles.isEmpty {
            SectionBlock(
                title: "Pinned files",
                trailing: AnyView(addAction("Add file") {
                    chooseFile(directories: false) { url in
                        store.addPinnedFile(path: url.path)
                        ui.showToast(.init(key: nil, message: "Pinned: \(url.lastPathComponent)"))
                    }
                })
            ) {
                ForEach(Array(g.pinnedFiles.enumerated()), id: \.element.id) { idx, item in
                    if idx > 0 { RowDivider() }
                    FileRow(
                        item: item,
                        onOpen: {
                            NSWorkspace.shared.open(item.url)
                            store.recordOpen(path: item.path)
                            ui.showToast(.init(key: item.slot.map { "⌃\($0)" }, message: "Opening \(item.name)"))
                            close()
                        }
                    )
                }
            }
        } else {
            // Empty pinned-files placeholder so the user can still drop / pick.
            SectionBlock(
                title: "Pinned files",
                trailing: AnyView(addAction("Add file") {
                    chooseFile(directories: false) { url in
                        store.addPinnedFile(path: url.path)
                    }
                })
            ) {
                EmptyRow(text: "Drop files here or click + Add file")
            }
        }
    }

    @ViewBuilder
    private func pinnedFoldersBlock(_ g: VaultGroup) -> some View {
        SectionBlock(
            title: "Pinned folders",
            trailing: AnyView(addAction("Add folder") {
                chooseFile(directories: true) { url in
                    store.addPinnedFolder(path: url.path)
                    ui.showToast(.init(key: nil, message: "Pinned: \(url.lastPathComponent)"))
                }
            })
        ) {
            if g.pinnedFolders.isEmpty {
                EmptyRow(text: "No folders pinned yet")
            } else {
                ForEach(Array(g.pinnedFolders.enumerated()), id: \.element.id) { idx, item in
                    if idx > 0 { RowDivider() }
                    FolderRow(item: item)
                }
            }
        }
    }

    @ViewBuilder
    private var browseBlock: some View {
        SectionBlock(title: "Browse") {
            ForEach(Array(browseEntries.enumerated()), id: \.offset) { idx, entry in
                if idx > 0 { RowDivider() }
                BrowseFolderRow(url: entry.url, label: entry.label, glyph: entry.glyph)
            }
        }
    }

    private struct BrowseEntry {
        let url: URL
        let label: String
        let glyph: String
    }

    private var browseEntries: [BrowseEntry] {
        let fm = FileManager.default
        var out: [BrowseEntry] = []
        if let u = fm.urls(for: .desktopDirectory, in: .userDomainMask).first {
            out.append(.init(url: u, label: "Desktop", glyph: "menubar.dock.rectangle"))
        }
        if let u = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
            out.append(.init(url: u, label: "Documents", glyph: "doc.fill"))
        }
        if let u = fm.urls(for: .downloadsDirectory, in: .userDomainMask).first {
            out.append(.init(url: u, label: "Downloads", glyph: "arrow.down.to.line"))
        }
        out.append(.init(url: fm.homeDirectoryForCurrentUser, label: "Home", glyph: "house.fill"))
        return out
    }

    @ViewBuilder
    private func smartFoldersBlock(_ g: VaultGroup) -> some View {
        SectionBlock(
            title: "Smart folders",
            trailing: AnyView(addAction("Add smart") { ui.addingSmartFolder = true })
        ) {
            if g.smartFolders.isEmpty {
                EmptyRow(text: "No smart folders yet")
            } else {
                ForEach(Array(g.smartFolders.enumerated()), id: \.element.id) { idx, sf in
                    if idx > 0 { RowDivider() }
                    SmartFolderRow(folder: sf)
                }
            }
        }
    }

    @ViewBuilder
    private var frecentBlock: some View {
        if store.config.settings.frecentEnabled && !store.config.frecent.isEmpty {
            SectionBlock(
                title: "Frecent",
                trailing: AnyView(
                    Button {
                        ui.showAllFrecent.toggle()
                    } label: {
                        Text(ui.showAllFrecent ? "Show fewer" : "Show more")
                            .font(VaultFont.kbd)
                            .foregroundColor(VaultColor.text2)
                    }
                    .buttonStyle(.plain)
                    .pointerOnHover()
                )
            ) {
                let limit = ui.showAllFrecent ? store.config.settings.frecentMaxItems * 2 : store.config.settings.frecentMaxItems
                let items = store.topFrecent(limit: limit).filter {
                    FileManager.default.fileExists(atPath: $0.path)
                }
                if items.isEmpty {
                    EmptyRow(text: "No frecent files yet")
                } else {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, entry in
                        if idx > 0 { RowDivider() }
                        FrecentRow(entry: entry, onOpen: {
                            NSWorkspace.shared.open(URL(fileURLWithPath: entry.path))
                            store.recordOpen(path: entry.path)
                            AppDelegate.shared?.panelController?.close()
                        })
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func addAction(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(VaultFont.sectionHeader)
                    .tracking(0.3)
            }
            .foregroundColor(accent)
        }
        .buttonStyle(.plain)
        .pointerOnHover()
    }

    private func chooseFile(directories: Bool, completion: @escaping (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !directories
        panel.canChooseDirectories = directories
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            completion(url)
        }
    }
}

// MARK: - Empty / placeholder rows

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 28))
                .foregroundColor(VaultColor.text3)
            Text("No files pinned yet.\nDrag files here or pick the section + buttons.")
                .multilineTextAlignment(.center)
                .font(VaultFont.body)
                .foregroundColor(VaultColor.text2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}

struct EmptyRow: View {
    let text: String
    var body: some View {
        Text(text)
            .font(VaultFont.rowSubtitle)
            .foregroundColor(VaultColor.text3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
    }
}

// MARK: - Search results (Vault + Spotlight)

struct SearchResultsView: View {
    let query: String
    let close: () -> Void
    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @StateObject private var spotlight = SpotlightSearch()

    var body: some View {
        VStack(spacing: 16) {
            vaultBlock
            // De-dupe Spotlight results against what's already in the Vault block.
            let macFolders = spotlight.folderHits.filter { url in
                !vaultHits.contains(where: { $0.path == url.path })
            }
            let macFiles = spotlight.fileHits.filter { url in
                !vaultHits.contains(where: { $0.path == url.path })
            }

            if !macFolders.isEmpty || !macFiles.isEmpty || spotlight.isSearching {
                SectionBlock(title: "From Mac (\(macFiles.count + macFolders.count))") {
                    if spotlight.isSearching && macFolders.isEmpty && macFiles.isEmpty {
                        EmptyRow(text: "Searching…")
                    } else {
                        ForEach(Array(macFolders.enumerated()), id: \.element) { idx, url in
                            if idx > 0 { RowDivider() }
                            SpotlightHitRow(url: url, isFolder: true, close: close)
                        }
                        if !macFolders.isEmpty && !macFiles.isEmpty { RowDivider() }
                        ForEach(Array(macFiles.enumerated()), id: \.element) { idx, url in
                            if idx > 0 { RowDivider() }
                            SpotlightHitRow(url: url, isFolder: false, close: close)
                        }
                    }
                }
            }
        }
        .onAppear { runSearch(query) }
        .onChange(of: query) { newValue in runSearch(newValue) }
        .onChange(of: store.config.settings.searchIgnored) { _ in runSearch(query) }
        .onChange(of: store.config.settings.searchSkipVendor) { _ in runSearch(query) }
        .onChange(of: store.config.settings.searchOnlyRecent) { _ in runSearch(query) }
        .onChange(of: store.config.settings.searchMaxAgeDays) { _ in runSearch(query) }
    }

    private func runSearch(_ q: String) {
        let s = store.config.settings
        var opts = SpotlightSearch.SearchOptions()
        opts.userIgnored = s.searchIgnored
        opts.skipVendor = s.searchSkipVendor
        opts.maxAgeDays = s.searchOnlyRecent ? s.searchMaxAgeDays : nil
        spotlight.search(q, options: opts)
    }

    @ViewBuilder
    private var vaultBlock: some View {
        SectionBlock(title: "From Vault (\(vaultHits.count))") {
            if vaultHits.isEmpty {
                EmptyRow(text: "No matches in pinned or frecent")
            } else {
                ForEach(Array(vaultHits.enumerated()), id: \.element.path) { idx, hit in
                    if idx > 0 { RowDivider() }
                    if hit.isFolder {
                        FolderRow(item: PinnedItem(id: hit.id, path: hit.path, slot: hit.slot))
                    } else {
                        FileRow(
                            item: PinnedItem(id: hit.id, path: hit.path, slot: hit.slot),
                            onOpen: {
                                NSWorkspace.shared.open(URL(fileURLWithPath: hit.path))
                                store.recordOpen(path: hit.path)
                                close()
                            }
                        )
                    }
                }
            }
        }
    }

    private var vaultHits: [Hit] {
        var scored: [(Hit, Int)] = []
        for g in store.config.groups {
            for f in g.pinnedFiles {
                if let s = FuzzyScorer.score(query, in: f.name) {
                    scored.append((Hit(id: f.id, path: f.path, slot: f.slot, isFolder: false), s))
                }
            }
            for f in g.pinnedFolders {
                if let s = FuzzyScorer.score(query, in: f.name) {
                    scored.append((Hit(id: f.id, path: f.path, slot: f.slot, isFolder: true), s))
                }
            }
        }
        for fr in store.config.frecent {
            let name = URL(fileURLWithPath: fr.path).lastPathComponent
            if let s = FuzzyScorer.score(query, in: name),
               !scored.contains(where: { $0.0.path == fr.path }) {
                scored.append((Hit(id: fr.path, path: fr.path, slot: nil, isFolder: false), s))
            }
        }
        return scored.sorted { $0.1 > $1.1 }.map(\.0)
    }

    struct Hit { let id: String; let path: String; let slot: Int?; let isFolder: Bool }
}

// MARK: - Spotlight hit row

struct SpotlightHitRow: View {
    let url: URL
    let isFolder: Bool
    let close: () -> Void

    @EnvironmentObject var store: VaultStore
    @EnvironmentObject var ui: PanelUIState
    @Environment(\.vaultAccent) private var accent: Color
    @State private var hovered = false
    @State private var localOpen = false

    private var rowH: CGFloat { store.config.settings.density.rowHeight }
    private var isSelected: Bool { !isFolder && ui.isSelected(url.path) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if isFolder {
                    RowGradientTile(glyph: "folder.fill", gradient: VaultGradient.accent)
                } else {
                    RowFileTile(url: url)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(url.lastPathComponent + (isFolder ? "/" : ""))
                        .font(VaultFont.rowTitle)
                        .foregroundColor(VaultColor.text1)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(displayDir)
                        .font(VaultFont.rowSubtitle)
                        .foregroundColor(VaultColor.text2)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 4)
                if isFolder {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11))
                        .foregroundColor(VaultColor.text3)
                        .rotationEffect(.degrees(localOpen ? 90 : 0))
                        .animation(.easeInOut(duration: 0.15), value: localOpen)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: rowH)
            .rowSelectionBackground(isSelected: isSelected, isHovered: hovered, accent: accent)
            .contentShape(Rectangle())
            .onHover { h in withAnimation(.easeInOut(duration: 0.1)) { hovered = h } }
            .onTapGesture(count: 2) {
                NSWorkspace.shared.open(url)
                if !isFolder {
                    store.recordOpen(path: url.path)
                    ui.clearSelection()
                    close()
                }
            }
            .onTapGesture(count: 1) {
                if isFolder {
                    localOpen.toggle()
                } else if ui.lastClickModifiers.contains(.command) {
                    ui.toggleSelection(url.path)
                } else {
                    ui.replaceSelection(with: [url.path])
                }
            }
            .contextMenu {
                Button(isFolder ? "Open in Finder" : "Open") { NSWorkspace.shared.open(url) }
                Button("Reveal in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
                Button("Copy path") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(url.path, forType: .string)
                }
                Divider()
                Button(isFolder ? "Pin folder" : "Pin file") {
                    if isFolder {
                        store.addPinnedFolder(path: url.path)
                    } else {
                        store.addPinnedFile(path: url.path)
                    }
                    ui.showToast(.init(key: nil, message: "Pinned: \(url.lastPathComponent)"))
                }
                Divider()
                Button(isFolder ? "Ignore this folder in search" : "Ignore parent folder in search") {
                    let target = isFolder ? url : url.deletingLastPathComponent()
                    let home = NSHomeDirectory()
                    let entry = target.path.hasPrefix(home)
                        ? "~" + target.path.dropFirst(home.count)
                        : target.path
                    let s = String(entry)
                    store.updateSettings {
                        if !$0.searchIgnored.contains(s) {
                            $0.searchIgnored.append(s)
                        }
                    }
                    ui.showToast(.init(key: nil, message: "Ignoring: \(target.lastPathComponent)"))
                }
            }
            .onDrag { makePanelSourceProvider(url: url) }

            if isFolder && localOpen {
                NestedFolderChildren(folderURL: url, depth: 1)
                    .transition(.opacity)
            }
        }
    }

    private var displayDir: String {
        let parent = url.deletingLastPathComponent().path
        let home = NSHomeDirectory()
        if parent.hasPrefix(home) { return "~" + parent.dropFirst(home.count) }
        return parent
    }
}
