import SwiftUI
import UniformTypeIdentifiers

struct PanelDropDelegate: DropDelegate {
    let ui: PanelUIState
    let store: VaultStore

    func validateDrop(info: DropInfo) -> Bool {
        // Skip internal row reorders — those are handled by per-row drop targets.
        if info.hasItemsConforming(to: [.vaultItemID, .vaultPanelSource]) { return false }
        return info.hasItemsConforming(to: [.fileURL])
    }

    func dropEntered(info: DropInfo) {
        Task { @MainActor in
            withAnimation(.easeInOut(duration: 0.15)) { ui.isDropTarget = true }
        }
    }

    func dropExited(info: DropInfo) {
        Task { @MainActor in
            withAnimation(.easeInOut(duration: 0.15)) { ui.isDropTarget = false }
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        // Defensive: still ignore internal reorders that somehow reach the panel.
        if info.hasItemsConforming(to: [.vaultItemID, .vaultPanelSource]) { return false }

        let providers = info.itemProviders(for: [.fileURL])
        for provider in providers {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                Task { @MainActor in handle(url) }
            }
        }
        Task { @MainActor in
            withAnimation(.easeInOut(duration: 0.15)) { ui.isDropTarget = false }
        }
        return true
    }

    @MainActor
    private func handle(_ url: URL) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return }
        if isDir.boolValue {
            store.addPinnedFolder(path: url.path)
            ui.showToast(.init(key: nil, message: "Pinned: \(url.lastPathComponent)"))
        } else {
            store.addPinnedFile(path: url.path)
            ui.showToast(.init(key: nil, message: "Pinned: \(url.lastPathComponent)"))
        }
    }
}
