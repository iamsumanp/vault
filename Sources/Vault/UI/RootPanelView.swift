import SwiftUI

struct RootPanelView: View {
    let close: () -> Void
    @EnvironmentObject var store: VaultStore
    @StateObject private var ui = PanelUIState()

    var body: some View {
        let width = CGFloat(store.config.settings.panelWidth)
        ZStack(alignment: .bottom) {
            VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
            VaultColor.surface

            VStack(spacing: 0) {
                SearchRow(text: $ui.search, close: close)
                    .padding(.horizontal, VaultMetric.outerInset)
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                if ui.search.isEmpty {
                    GroupTabBar()
                        .frame(height: VaultMetric.zoneTabsHeight)

                    AppContextStrip()
                        .frame(height: VaultMetric.zoneAppContextHeight)

                    Rectangle().fill(VaultColor.hairline).frame(height: 1)
                }

                BodyView(ui: ui, close: close)

                Rectangle().fill(VaultColor.hairline).frame(height: 1)

                FooterHintBar()
                    .frame(height: VaultMetric.zoneFooterHeight)
            }
            .frame(width: width)

            if ui.isDropTarget {
                DropOverlay()
                    .clipShape(RoundedRectangle(cornerRadius: VaultMetric.panelCornerRadius))
                    .transition(.opacity)
            }

            if let t = ui.toast {
                ToastView(toast: t)
                    .padding(.bottom, VaultMetric.zoneFooterHeight + 8)
                    .transition(.opacity)
            }
        }
        .frame(width: width)
        .clipShape(RoundedRectangle(cornerRadius: VaultMetric.panelCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: VaultMetric.panelCornerRadius)
                .stroke(VaultColor.panelBorder, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 30, y: 16)
        .tint(VaultAccent.resolve(store.config.settings))
        .environment(\.vaultAccent, VaultAccent.resolve(store.config.settings))
        .environmentObject(ui)
        .onAppear { wirePanel() }
        .onDrop(of: [.fileURL], delegate: PanelDropDelegate(ui: ui, store: store))
    }

    /// Wire ⌘A / Esc / arrow keys / ↵ / ⌘↵ on the underlying NSPanel.
    /// Capture-by-reference: every call reads live values from `ui` and `store`.
    private func wirePanel() {
        guard let panel = AppDelegate.shared?.panelController?.nsPanel else { return }

        panel.onSelectAll = { ui.selectAll(paths: visibleFilePaths()) }

        panel.onEscape = {
            if !ui.selection.isEmpty {
                ui.clearSelection()
                return true
            }
            return false
        }

        panel.onArrowDown = { moveFocus(by: 1) }
        panel.onArrowUp = { moveFocus(by: -1) }

        panel.onEnter = {
            guard let path = focusedPath() else { return }
            let url = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: path) else { return }
            NSWorkspace.shared.open(url)
            store.recordOpen(path: path)
            ui.clearSelection()
            close()
        }

        panel.onCmdEnter = {
            guard let path = focusedPath() else { return }
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        }
    }

    private func focusedPath() -> String? {
        // Prefer the most-recently-touched item in the selection; otherwise
        // fall back to the first selected.
        ui.lastSelected ?? ui.selection.first
    }

    private func moveFocus(by delta: Int) {
        let paths = visibleFilePaths()
        guard !paths.isEmpty else { return }
        let current = focusedPath()
        let currentIdx = current.flatMap { paths.firstIndex(of: $0) } ?? -1
        let nextIdx = max(0, min(paths.count - 1, currentIdx + delta))
        ui.replaceSelection(with: [paths[nextIdx]])
    }

    /// Files the user can currently see — pinned files in the active group plus
    /// the visible portion of frecent. Used for ⌘A.
    private func visibleFilePaths() -> [String] {
        guard let g = store.activeGroup else { return [] }
        var paths = g.pinnedFiles.map(\.path).filter { FileManager.default.fileExists(atPath: $0) }
        if store.config.settings.frecentEnabled {
            let limit = ui.showAllFrecent
                ? store.config.settings.frecentMaxItems * 2
                : store.config.settings.frecentMaxItems
            for entry in store.topFrecent(limit: limit) where FileManager.default.fileExists(atPath: entry.path) {
                if !paths.contains(entry.path) { paths.append(entry.path) }
            }
        }
        return paths
    }
}

@MainActor
final class PanelUIState: ObservableObject {
    @Published var search: String = ""
    @Published var expandedFolders: Set<String> = []
    @Published var expandedSmart: Set<String> = []
    @Published var showAllFrecent: Bool = false
    @Published var isDropTarget: Bool = false
    @Published var toast: ToastMessage? = nil
    @Published var contextTarget: ContextTarget? = nil
    @Published var assignTarget: PinnedItem? = nil
    @Published var moveTarget: PinnedItem? = nil
    @Published var addingGroup: Bool = false
    @Published var addingSmartFolder: Bool = false

    /// Selected file paths (anywhere a file appears — pinned files, frecent,
    /// smart-folder children, search results). Folder rows are not selectable.
    @Published var selection: Set<String> = []
    var lastSelected: String? = nil

    private var toastTimer: DispatchWorkItem?

    func showToast(_ message: ToastMessage) {
        toast = message
        toastTimer?.cancel()
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeIn(duration: 0.2)) { self?.toast = nil }
        }
        toastTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }

    // MARK: - Selection

    func isSelected(_ path: String) -> Bool { selection.contains(path) }

    func replaceSelection(with paths: [String]) {
        selection = Set(paths)
        lastSelected = paths.last
    }

    func toggleSelection(_ path: String) {
        if selection.contains(path) {
            selection.remove(path)
            if lastSelected == path { lastSelected = selection.first }
        } else {
            selection.insert(path)
            lastSelected = path
        }
    }

    func clearSelection() {
        selection.removeAll()
        lastSelected = nil
    }

    func selectAll(paths: [String]) {
        selection = Set(paths)
        lastSelected = paths.last
    }
}

struct ContextTarget: Identifiable, Equatable {
    let id: String
    let isFolder: Bool
    let location: CGPoint
}

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let key: String?
    let message: String
}
