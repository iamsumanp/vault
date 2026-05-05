import Cocoa
import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static var shared: AppDelegate!

    let store = VaultStore()
    var statusController: StatusBarController!
    var panelController: PanelController!
    var settingsWindow: NSWindow?
    var hotkeyManager: GlobalHotkeyManager!
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        NSApp.setActivationPolicy(.accessory)

        panelController = PanelController(store: store)
        statusController = StatusBarController(
            store: store,
            onClick: { [weak self] in self?.togglePanel() },
            onRightClick: { [weak self] in self?.showStatusMenu() }
        )

        hotkeyManager = GlobalHotkeyManager(store: store)
        hotkeyManager.onTogglePanel = { [weak self] in self?.togglePanel() }
        hotkeyManager.onOpenSlot = { [weak self] n in self?.openSlot(n) }
        hotkeyManager.start()

        store.$config
            .map(\.activeGroupID)
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.statusController?.refresh()
            }
            .store(in: &cancellables)
    }

    func togglePanel() {
        if panelController.isVisible {
            panelController.close()
            statusController.setActive(false)
        } else {
            guard let button = statusController.button else { return }
            panelController.open(below: button)
            statusController.setActive(true)
        }
    }

    func openSlot(_ n: Int) {
        guard let group = store.activeGroup else { return }
        let all = group.pinnedFiles + group.pinnedFolders
        guard let item = all.first(where: { $0.slot == n }) else { return }
        let url = item.url
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.open(url)
            store.recordOpen(path: url.path)
        } else {
            NSSound.beep()
        }
    }

    func showStatusMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open Vault", action: #selector(togglePanelAction), keyEquivalent: " "))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit Vault", action: #selector(quit), keyEquivalent: "q"))
        statusController.statusItem.menu = menu
        statusController.statusItem.button?.performClick(nil)
        statusController.statusItem.menu = nil
    }

    @objc private func togglePanelAction() { togglePanel() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc func showSettings() {
        if settingsWindow == nil {
            let view = SettingsView().environmentObject(store)
            let host = NSHostingView(rootView: view)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 720, height: 540),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.title = "Vault Settings"
            window.titleVisibility = .visible
            window.titlebarAppearsTransparent = false
            window.contentView = host
            window.center()
            window.isReleasedWhenClosed = false
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.saveNow()
    }
}
