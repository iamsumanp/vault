import Foundation
import Combine
import AppKit

@MainActor
final class VaultStore: ObservableObject {
    @Published private(set) var config: VaultConfig
    @Published var detectedAppName: String = "Finder"
    @Published var detectedBundleID: String = "com.apple.finder"

    private var saveDebounce: DispatchWorkItem?

    init(config: VaultConfig = Persistence.load()) {
        self.config = config
        applyTheme()
        observeFrontmostApp()
        updateFrontmost()
    }

    /// Apply the user's selected appearance to the running NSApp so the panel
    /// and Settings window switch immediately. Re-runs on every settings update.
    func applyTheme() {
        switch config.settings.theme {
        case .system: NSApp.appearance = nil
        case .light:  NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:   NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    // MARK: - Convenience

    var activeGroup: VaultGroup? {
        config.groups.first(where: { $0.id == config.activeGroupID })
    }

    var activeGroupIndex: Int? {
        config.groups.firstIndex(where: { $0.id == config.activeGroupID })
    }

    func setActiveGroup(id: String) {
        guard config.groups.contains(where: { $0.id == id }) else { return }
        config.activeGroupID = id
        scheduleSave()
    }

    func cycleGroup() {
        guard !config.groups.isEmpty else { return }
        let i = activeGroupIndex ?? -1
        let next = (i + 1) % config.groups.count
        setActiveGroup(id: config.groups[next].id)
    }

    // MARK: - Groups

    func addGroup(named name: String) {
        let id = name.lowercased().replacingOccurrences(of: " ", with: "-") + "-" + UUID().uuidString.prefix(4)
        let g = VaultGroup(id: String(id), name: name, appContextApps: [], pinnedFiles: [], pinnedFolders: [], smartFolders: SmartFolder.builtIns)
        config.groups.append(g)
        config.activeGroupID = g.id
        scheduleSave()
    }

    func renameGroup(id: String, to name: String) {
        guard let i = config.groups.firstIndex(where: { $0.id == id }) else { return }
        config.groups[i].name = name
        scheduleSave()
    }

    func deleteGroup(id: String) {
        config.groups.removeAll(where: { $0.id == id })
        if config.activeGroupID == id, let first = config.groups.first {
            config.activeGroupID = first.id
        }
        scheduleSave()
    }

    func mapApps(toGroup id: String, bundleIDs: [String]) {
        guard let i = config.groups.firstIndex(where: { $0.id == id }) else { return }
        config.groups[i].appContextApps = bundleIDs
        scheduleSave()
    }

    // MARK: - Pinned items

    func nextFreeSlot(in group: VaultGroup) -> Int? {
        let used: Set<Int> = Set((group.pinnedFiles + group.pinnedFolders).compactMap(\.slot))
        return (1...9).first(where: { !used.contains($0) })
    }

    func addPinnedFile(path: String) {
        guard let gi = activeGroupIndex else { return }
        if config.groups[gi].pinnedFiles.contains(where: { $0.path == path }) { return }
        let slot = nextFreeSlot(in: config.groups[gi])
        config.groups[gi].pinnedFiles.append(PinnedItem(path: path, slot: slot))
        scheduleSave()
    }

    func addPinnedFolder(path: String) {
        guard let gi = activeGroupIndex else { return }
        if config.groups[gi].pinnedFolders.contains(where: { $0.path == path }) { return }
        let slot = nextFreeSlot(in: config.groups[gi])
        config.groups[gi].pinnedFolders.append(PinnedItem(path: path, slot: slot))
        scheduleSave()
    }

    func removePinned(itemID: String) {
        guard let gi = activeGroupIndex else { return }
        config.groups[gi].pinnedFiles.removeAll(where: { $0.id == itemID })
        config.groups[gi].pinnedFolders.removeAll(where: { $0.id == itemID })
        scheduleSave()
    }

    func reorderPinnedFiles(from source: IndexSet, to destination: Int) {
        guard let gi = activeGroupIndex else { return }
        config.groups[gi].pinnedFiles.move(fromOffsets: source, toOffset: destination)
        scheduleSave()
    }

    func reorderPinnedFolders(from source: IndexSet, to destination: Int) {
        guard let gi = activeGroupIndex else { return }
        config.groups[gi].pinnedFolders.move(fromOffsets: source, toOffset: destination)
        scheduleSave()
    }

    /// Move `sourceID` to immediately before `targetID` (or to the end if `targetID == nil`)
    /// within whichever pinned section it lives in. Items can only reorder within their
    /// own section (files stay in files, folders stay in folders).
    func reorderInsert(sourceID: String, before targetID: String?) {
        guard let gi = activeGroupIndex else { return }

        if let srcIdx = config.groups[gi].pinnedFiles.firstIndex(where: { $0.id == sourceID }) {
            let item = config.groups[gi].pinnedFiles.remove(at: srcIdx)
            let dstIdx: Int
            if let targetID, let i = config.groups[gi].pinnedFiles.firstIndex(where: { $0.id == targetID }) {
                dstIdx = i
            } else {
                dstIdx = config.groups[gi].pinnedFiles.count
            }
            config.groups[gi].pinnedFiles.insert(item, at: dstIdx)
            scheduleSave()
            return
        }

        if let srcIdx = config.groups[gi].pinnedFolders.firstIndex(where: { $0.id == sourceID }) {
            let item = config.groups[gi].pinnedFolders.remove(at: srcIdx)
            let dstIdx: Int
            if let targetID, let i = config.groups[gi].pinnedFolders.firstIndex(where: { $0.id == targetID }) {
                dstIdx = i
            } else {
                dstIdx = config.groups[gi].pinnedFolders.count
            }
            config.groups[gi].pinnedFolders.insert(item, at: dstIdx)
            scheduleSave()
        }
    }

    func assignSlot(itemID: String, slot: Int?) {
        guard let gi = activeGroupIndex else { return }
        // Free slot from any other item in the same group
        if let s = slot {
            for i in 0..<config.groups[gi].pinnedFiles.count where config.groups[gi].pinnedFiles[i].slot == s {
                config.groups[gi].pinnedFiles[i].slot = nil
            }
            for i in 0..<config.groups[gi].pinnedFolders.count where config.groups[gi].pinnedFolders[i].slot == s {
                config.groups[gi].pinnedFolders[i].slot = nil
            }
        }
        if let i = config.groups[gi].pinnedFiles.firstIndex(where: { $0.id == itemID }) {
            config.groups[gi].pinnedFiles[i].slot = slot
        } else if let i = config.groups[gi].pinnedFolders.firstIndex(where: { $0.id == itemID }) {
            config.groups[gi].pinnedFolders[i].slot = slot
        }
        scheduleSave()
    }

    func swapSlots(itemA: String, itemB: String) {
        guard let gi = activeGroupIndex else { return }
        let allItems = config.groups[gi].pinnedFiles + config.groups[gi].pinnedFolders
        guard let a = allItems.first(where: { $0.id == itemA }),
              let b = allItems.first(where: { $0.id == itemB }) else { return }
        let aSlot = a.slot
        let bSlot = b.slot
        // Apply A → bSlot
        if let i = config.groups[gi].pinnedFiles.firstIndex(where: { $0.id == itemA }) {
            config.groups[gi].pinnedFiles[i].slot = bSlot
        } else if let i = config.groups[gi].pinnedFolders.firstIndex(where: { $0.id == itemA }) {
            config.groups[gi].pinnedFolders[i].slot = bSlot
        }
        // Apply B → aSlot
        if let i = config.groups[gi].pinnedFiles.firstIndex(where: { $0.id == itemB }) {
            config.groups[gi].pinnedFiles[i].slot = aSlot
        } else if let i = config.groups[gi].pinnedFolders.firstIndex(where: { $0.id == itemB }) {
            config.groups[gi].pinnedFolders[i].slot = aSlot
        }
        scheduleSave()
    }

    func moveItem(itemID: String, toGroup destID: String) {
        guard let srcGI = activeGroupIndex,
              let destGI = config.groups.firstIndex(where: { $0.id == destID }),
              srcGI != destGI else { return }

        if let i = config.groups[srcGI].pinnedFiles.firstIndex(where: { $0.id == itemID }) {
            var item = config.groups[srcGI].pinnedFiles.remove(at: i)
            item.slot = nextFreeSlot(in: config.groups[destGI])
            config.groups[destGI].pinnedFiles.append(item)
        } else if let i = config.groups[srcGI].pinnedFolders.firstIndex(where: { $0.id == itemID }) {
            var item = config.groups[srcGI].pinnedFolders.remove(at: i)
            item.slot = nextFreeSlot(in: config.groups[destGI])
            config.groups[destGI].pinnedFolders.append(item)
        }
        scheduleSave()
    }

    // MARK: - Smart folders

    func addSmartFolder(_ sf: SmartFolder) {
        guard let gi = activeGroupIndex else { return }
        config.groups[gi].smartFolders.append(sf)
        scheduleSave()
    }

    func removeSmartFolder(id: String) {
        guard let gi = activeGroupIndex else { return }
        config.groups[gi].smartFolders.removeAll(where: { $0.id == id })
        scheduleSave()
    }

    // MARK: - Frecent

    func recordOpen(path: String) {
        guard config.settings.frecentEnabled else { return }
        if let i = config.frecent.firstIndex(where: { $0.path == path }) {
            config.frecent[i].opens += 1
            config.frecent[i].lastOpened = Date()
        } else {
            config.frecent.append(FrecentEntry(path: path, opens: 1, lastOpened: Date()))
        }
        // Prune entries to non-existent files when list grows large
        if config.frecent.count > 200 {
            config.frecent.removeAll(where: { !FileManager.default.fileExists(atPath: $0.path) })
        }
        scheduleSave()
    }

    func clearFrecent() {
        config.frecent = []
        scheduleSave()
    }

    func topFrecent(limit: Int) -> [FrecentEntry] {
        let now = Date()
        return config.frecent
            .sorted { $0.score(now: now) > $1.score(now: now) }
            .prefix(limit)
            .map { $0 }
    }

    // MARK: - Settings

    func updateSettings(_ apply: (inout VaultSettings) -> Void) {
        apply(&config.settings)
        applyTheme()
        scheduleSave()
    }

    // MARK: - Persistence

    private func scheduleSave() {
        saveDebounce?.cancel()
        let snapshot = config
        let work = DispatchWorkItem { Persistence.save(snapshot) }
        saveDebounce = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    func saveNow() {
        saveDebounce?.cancel()
        Persistence.save(config)
    }

    // MARK: - Frontmost app detection

    private func observeFrontmostApp() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(self, selector: #selector(frontmostChanged(_:)),
                       name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    @objc private func frontmostChanged(_ n: Notification) {
        updateFrontmost()
    }

    private func updateFrontmost() {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        detectedAppName = app.localizedName ?? "Unknown"
        detectedBundleID = app.bundleIdentifier ?? ""

        if config.settings.appContextEnabled,
           let g = config.groups.first(where: { $0.appContextApps.contains(detectedBundleID) }),
           g.id != config.activeGroupID {
            setActiveGroup(id: g.id)
        }
    }
}
