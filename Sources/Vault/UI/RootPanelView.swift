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
    }

    /// Hand the controller a live reference to PanelUIState so its
    /// pre-wired key handlers (arrow keys, ↵, ⌘↵, ⌘A) can drive selection.
    private func wirePanel() {
        AppDelegate.shared?.panelController?.ui = ui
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

    /// Captured by the panel's local mouseDown monitor *before* SwiftUI
    /// dispatches a tap, so per-row tap closures see the actual modifier
    /// state of the click. Reading `NSEvent.modifierFlags` inside a SwiftUI
    /// tap closure proved unreliable on macOS 13 (returns 0 sometimes), and
    /// `.modifiers(.command)` on TapGesture also misses clicks intermittently
    /// when there's an `.onDrag` on the same view.
    var lastClickModifiers: NSEvent.ModifierFlags = []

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

    /// Shift-click range select. Selects everything between `anchor` and `to`
    /// inclusive, ordered by their positions in `paths`. Falls back to a
    /// single-path selection if either path isn't in the list.
    func extendSelection(from anchor: String, to target: String, in paths: [String]) {
        guard let a = paths.firstIndex(of: anchor),
              let b = paths.firstIndex(of: target) else {
            replaceSelection(with: [target])
            return
        }
        let lo = min(a, b), hi = max(a, b)
        selection = Set(paths[lo...hi])
        lastSelected = target
    }

    /// Collapse expansions, clear search/selection, and drop transient view
    /// state so the next open looks like a fresh launch. Sheets/toasts are
    /// left alone — they're transient already and tied to system UI.
    func resetView() {
        search = ""
        expandedFolders.removeAll()
        expandedSmart.removeAll()
        showAllFrecent = false
        selection.removeAll()
        lastSelected = nil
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
