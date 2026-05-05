import SwiftUI
import AppKit

// MARK: - Top-level

struct SettingsView: View {
    @EnvironmentObject var store: VaultStore
    @State private var tab: SettingsTab = .general

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: $tab)
                .frame(width: 188)
            Rectangle().fill(VaultColor.hairline).frame(width: 1)
            ZStack {
                VaultColor.surface.opacity(0.001) // gives the right click target
                ScrollView {
                    Group {
                        switch tab {
                        case .general:    GeneralPane()
                        case .appearance: AppearancePane()
                        case .spaces:     SpacesPane()
                        case .smart:      SmartPane()
                        case .hotkeys:    HotkeysPane()
                        case .about:      AboutPane()
                        }
                    }
                    .padding(20)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 720, height: 540)
        .tint(VaultAccent.resolve(store.config.settings))
        .environment(\.vaultAccent, VaultAccent.resolve(store.config.settings))
    }
}

enum SettingsTab: String, CaseIterable, Hashable {
    case general, appearance, spaces, smart, hotkeys, about

    var label: String {
        switch self {
        case .general: return "General"
        case .appearance: return "Appearance"
        case .spaces: return "Spaces"
        case .smart: return "Smart folders"
        case .hotkeys: return "Hotkeys"
        case .about: return "About"
        }
    }

    var icon: String {
        switch self {
        case .general: return "gearshape.fill"
        case .appearance: return "paintbrush.fill"
        case .spaces: return "rectangle.3.group.fill"
        case .smart: return "sparkles"
        case .hotkeys: return "keyboard.fill"
        case .about: return "info.circle.fill"
        }
    }

    var iconColor: LinearGradient {
        switch self {
        case .general: return VaultGradient.neutral
        case .appearance: return VaultGradient.purple
        case .spaces: return VaultGradient.blue
        case .smart: return VaultGradient.yellow
        case .hotkeys: return VaultGradient.orange
        case .about: return VaultGradient.accent
        }
    }
}

// MARK: - Sidebar

private struct SettingsSidebar: View {
    @Binding var selection: SettingsTab

    var body: some View {
        ZStack(alignment: .topLeading) {
            VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
            VStack(alignment: .leading, spacing: 2) {
                Color.clear.frame(height: 12)
                ForEach(SettingsTab.allCases, id: \.self) { tab in
                    SidebarRow(tab: tab, isActive: tab == selection) {
                        selection = tab
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 8)
        }
    }
}

private struct SidebarRow: View {
    let tab: SettingsTab
    let isActive: Bool
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5).fill(tab.iconColor)
                    Image(systemName: tab.icon)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                }
                .frame(width: 22, height: 22)

                Text(tab.label)
                    .font(.system(size: 13, weight: isActive ? .medium : .regular))
                    .foregroundColor(VaultColor.text1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isActive ? Color.primary.opacity(0.07) : (hovered ? Color.primary.opacity(0.04) : Color.clear))
            )
        }
        .buttonStyle(.plain)
        .pointerOnHover()
        .onHover { hovered = $0 }
    }
}

// MARK: - Reusable settings building blocks

struct SettingsBlock<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.6)
                .foregroundColor(VaultColor.text3)
                .padding(.bottom, 6)

            VStack(spacing: 0) { content() }
                .background(RoundedRectangle(cornerRadius: 10).fill(VaultColor.blockFill))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(VaultColor.hairline, lineWidth: 1))
        }
    }
}

struct SettingsRow<Control: View>: View {
    let label: String
    var hint: String? = nil
    var isFirst: Bool = false
    @ViewBuilder var control: () -> Control

    var body: some View {
        VStack(spacing: 0) {
            if !isFirst {
                Rectangle().fill(VaultColor.hairline).frame(height: 1)
            }
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.system(size: 13))
                        .foregroundColor(VaultColor.text1)
                    if let hint {
                        Text(hint)
                            .font(.system(size: 11.5))
                            .foregroundColor(VaultColor.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                control()
            }
            .frame(minHeight: 44)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
        }
    }
}

struct InfoCallout: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 14))
                .foregroundColor(.accentColor)
            Text(text)
                .font(.system(size: 12))
                .foregroundColor(VaultColor.text1)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(Color.accentColor.opacity(0.10))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.accentColor.opacity(0.25), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct KeycapBig: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundColor(VaultColor.text1)
            .padding(.horizontal, 6)
            .frame(minWidth: 22, minHeight: 22)
            .background(RoundedRectangle(cornerRadius: 5).fill(VaultColor.fieldFill))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(VaultColor.hairline, lineWidth: 0.5))
    }
}

struct KeycapRow: View {
    let parts: [String]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(parts.enumerated()), id: \.offset) { i, part in
                if i > 0 {
                    Text("+")
                        .font(.system(size: 11))
                        .foregroundColor(VaultColor.text2)
                }
                KeycapBig(text: part)
            }
        }
    }
}

// MARK: - Panes

private struct GeneralPane: View {
    @EnvironmentObject var store: VaultStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsBlock(title: "Appearance") {
                SettingsRow(label: "Theme", isFirst: true) {
                    Picker("", selection: themeBinding) {
                        ForEach(ThemeMode.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 220)
                }
                SettingsRow(label: "Accent") {
                    Picker("", selection: accentBinding) {
                        ForEach(AccentChoice.allCases) { Text($0.label).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 160)
                }
                SettingsRow(label: "Custom accent",
                            hint: "Used when Accent is set to Custom") {
                    ColorPicker("", selection: customAccentBinding, supportsOpacity: false)
                        .labelsHidden()
                        .frame(width: 60)
                }
            }

            SettingsBlock(title: "Layout") {
                SettingsRow(label: "Density", isFirst: true) {
                    Picker("", selection: densityBinding) {
                        ForEach(DensityMode.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 260)
                }
                SettingsRow(label: "Show app context strip",
                            hint: "Displays the frontmost app at the top of Vault") {
                    Toggle("", isOn: appCtxBinding)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SettingsBlock(title: "Behavior") {
                SettingsRow(label: "Open hotkey",
                            hint: "Two shortcuts open the panel.",
                            isFirst: true) {
                    HStack(spacing: 6) {
                        KeycapRow(parts: ["⌃", "Space"])
                        Text("or").font(.system(size: 11)).foregroundColor(VaultColor.text2)
                        KeycapRow(parts: ["⌘", "⇧", "G"])
                    }
                }
                SettingsRow(label: "Launch at login") {
                    Toggle("", isOn: launchBinding)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                SettingsRow(label: "Show \"Vault\" label in menu bar") {
                    Toggle("", isOn: showLabelBinding)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SearchIgnoreBlock()

            InfoCallout(text: "Grant Accessibility permission in System Settings → Privacy & Security → Accessibility for global hotkeys to work.")

            Spacer(minLength: 0)
        }
    }

    private var themeBinding: Binding<ThemeMode> {
        Binding(get: { store.config.settings.theme },
                set: { v in store.updateSettings { $0.theme = v } })
    }
    private var accentBinding: Binding<AccentChoice> {
        Binding(get: { store.config.settings.accent },
                set: { v in store.updateSettings { $0.accent = v } })
    }
    private var customAccentBinding: Binding<Color> {
        Binding(
            get: { Color(hex: store.config.settings.customAccentHex) ?? .accentColor },
            set: { v in
                store.updateSettings {
                    $0.customAccentHex = v.toHex()
                    $0.accent = .custom
                }
            }
        )
    }
    private var densityBinding: Binding<DensityMode> {
        Binding(get: { store.config.settings.density },
                set: { v in store.updateSettings { $0.density = v } })
    }
    private var appCtxBinding: Binding<Bool> {
        Binding(get: { store.config.settings.appContextEnabled },
                set: { v in store.updateSettings { $0.appContextEnabled = v } })
    }
    private var launchBinding: Binding<Bool> {
        Binding(get: { store.config.settings.launchAtLogin },
                set: { v in store.updateSettings { $0.launchAtLogin = v } })
    }
    private var showLabelBinding: Binding<Bool> {
        Binding(get: { store.config.settings.showLabel },
                set: { v in store.updateSettings { $0.showLabel = v } })
    }
}

private struct SearchIgnoreBlock: View {
    @EnvironmentObject var store: VaultStore
    @State private var newEntry: String = ""

    var body: some View {
        SettingsBlock(title: "Search") {
            // Auto-skip presets — most users want both ON.
            SettingsRow(label: "Skip vendor & SDK folders",
                        hint: "Auto-skips Cellar, Pods, vendor, *_sdk, *_cli, google-cloud-sdk, etc.",
                        isFirst: true) {
                Toggle("", isOn: Binding(
                    get: { store.config.settings.searchSkipVendor },
                    set: { v in store.updateSettings { $0.searchSkipVendor = v } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            SettingsRow(label: "Only show recently modified",
                        hint: "Strips installed-once-never-touched files. Off = no recency filter.") {
                Toggle("", isOn: Binding(
                    get: { store.config.settings.searchOnlyRecent },
                    set: { v in store.updateSettings { $0.searchOnlyRecent = v } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            if store.config.settings.searchOnlyRecent {
                SettingsRow(label: "Within",
                            hint: "Maximum age of a file (last modified) for it to appear in search.") {
                    Picker("", selection: Binding(
                        get: { store.config.settings.searchMaxAgeDays },
                        set: { v in store.updateSettings { $0.searchMaxAgeDays = v } }
                    )) {
                        Text("30 days").tag(30)
                        Text("90 days").tag(90)
                        Text("180 days").tag(180)
                        Text("1 year").tag(365)
                        Text("2 years").tag(730)
                    }
                    .labelsHidden()
                    .frame(width: 130)
                }
            }
            // Custom ignore list below the presets.
            // Existing entries
            let entries = store.config.settings.searchIgnored
            if entries.isEmpty {
                SettingsRow(label: "No custom ignored folders",
                            hint: "Bare names match anywhere; ~/path or /path excludes a subtree.",
                            isFirst: false) { EmptyView() }
            } else {
                ForEach(Array(entries.enumerated()), id: \.offset) { idx, entry in
                    SettingsRow(label: entry,
                                hint: nil,
                                isFirst: false) {
                        Button(role: .destructive) {
                            store.updateSettings { s in
                                var arr = s.searchIgnored
                                arr.remove(at: idx)
                                s.searchIgnored = arr
                            }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundColor(.red.opacity(0.75))
                                .font(.system(size: 14))
                        }
                        .buttonStyle(.plain)
                        .pointerOnHover()
                    }
                }
            }

            // Adder row
            SettingsRow(label: "Add ignored folder or path",
                        hint: "Bare name (e.g. node_modules) matches anywhere; ~/path or /path excludes a subtree",
                        isFirst: false) {
                HStack(spacing: 6) {
                    TextField("name or ~/path", text: $newEntry)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 200)
                        .onSubmit(add)
                    Button("Add", action: add)
                        .disabled(newEntry.trimmingCharacters(in: .whitespaces).isEmpty)
                    Button("Browse…") { pickFolder() }
                        .pointerOnHover()
                }
            }
        }
    }

    private func add() {
        let trimmed = newEntry.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.updateSettings { s in
            if !s.searchIgnored.contains(trimmed) {
                s.searchIgnored.append(trimmed)
            }
        }
        newEntry = ""
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            // Store as ~-relative when inside home for portability.
            let home = NSHomeDirectory()
            let path = url.path
            let entry = path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
            newEntry = String(entry)
            add()
        }
    }
}

private struct AppearancePane: View {
    @EnvironmentObject var store: VaultStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsBlock(title: "Visuals") {
                SettingsRow(label: "Theme", isFirst: true) {
                    Picker("", selection: Binding(
                        get: { store.config.settings.theme },
                        set: { v in store.updateSettings { $0.theme = v } }
                    )) { ForEach(ThemeMode.allCases) { Text($0.label).tag($0) } }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 220)
                }
                SettingsRow(label: "Density") {
                    Picker("", selection: Binding(
                        get: { store.config.settings.density },
                        set: { v in store.updateSettings { $0.density = v } }
                    )) { ForEach(DensityMode.allCases) { Text($0.label).tag($0) } }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 260)
                }
            }

            SettingsBlock(title: "Panel") {
                SettingsRow(label: "Width",
                            hint: "Width of the floating panel in pixels",
                            isFirst: true) {
                    HStack {
                        Slider(value: Binding(
                            get: { store.config.settings.panelWidth },
                            set: { v in store.updateSettings { $0.panelWidth = v } }
                        ), in: 320...480, step: 10)
                            .frame(width: 180)
                        Text("\(Int(store.config.settings.panelWidth))px")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(VaultColor.text2)
                            .frame(width: 50, alignment: .trailing)
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }
}

private struct SpacesPane: View {
    @EnvironmentObject var store: VaultStore
    @State private var newName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsBlock(title: "Spaces") {
                ForEach(Array(store.config.groups.enumerated()), id: \.element.id) { idx, g in
                    SettingsRow(label: g.name,
                                hint: g.appContextApps.isEmpty ? "No app context mapping" : "Auto-switches for: \(g.appContextApps.joined(separator: ", "))",
                                isFirst: idx == 0) {
                        Button("Delete", role: .destructive) {
                            store.deleteGroup(id: g.id)
                        }
                        .disabled(store.config.groups.count <= 1)
                    }
                }
            }

            HStack {
                TextField("New space name", text: $newName)
                    .textFieldStyle(.roundedBorder)
                Button("Add") {
                    let t = newName.trimmingCharacters(in: .whitespaces)
                    if !t.isEmpty { store.addGroup(named: t); newName = "" }
                }
            }

            Spacer(minLength: 0)
        }
    }
}

private struct SmartPane: View {
    @EnvironmentObject var store: VaultStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let g = store.activeGroup {
                SettingsBlock(title: "Smart folders — \(g.name)") {
                    if g.smartFolders.isEmpty {
                        SettingsRow(label: "No smart folders yet", isFirst: true) {
                            EmptyView()
                        }
                    } else {
                        ForEach(Array(g.smartFolders.enumerated()), id: \.element.id) { idx, sf in
                            SettingsRow(label: sf.name,
                                        hint: ruleDescription(sf.rule),
                                        isFirst: idx == 0) {
                                Button("Delete", role: .destructive) {
                                    store.removeSmartFolder(id: sf.id)
                                }
                            }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func ruleDescription(_ rule: SmartRule) -> String {
        switch rule {
        case .modifiedWithin(let h): return "Modified within \(h)h"
        case .modifiedInDownloads(let h): return "Downloads in \(h)h"
        case .inCurrentProject: return "Current project"
        case .largeInPinned(let mb): return "≥\(mb)MB in pinned"
        case .recentlyOpened: return "Recently opened"
        case .nameContains(let s): return "Name contains \"\(s)\""
        case .extensionIs(let s): return "Extension is .\(s)"
        case .sizeOver(let mb): return "Size ≥ \(mb)MB"
        case .pathContains(let s): return "Path contains \"\(s)\""
        }
    }
}

private struct HotkeysPane: View {
    @EnvironmentObject var store: VaultStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsBlock(title: "Global") {
                SettingsRow(label: "Open Vault",
                            hint: "Two equivalent shortcuts — use whichever doesn't collide with your other tools.",
                            isFirst: true) {
                    HStack(spacing: 6) {
                        KeycapRow(parts: ["⌃", "Space"])
                        Text("or").font(.system(size: 11)).foregroundColor(VaultColor.text2)
                        KeycapRow(parts: ["⌘", "⇧", "G"])
                    }
                }
                SettingsRow(label: "Cycle groups") {
                    KeycapRow(parts: ["⌃", "G"])
                }
            }

            SettingsBlock(title: "Pin slots") {
                ForEach(1...9, id: \.self) { n in
                    SettingsRow(label: "Slot \(n)",
                                hint: occupant(n),
                                isFirst: n == 1) {
                        KeycapRow(parts: ["⌃", "\(n)"])
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    private func occupant(_ n: Int) -> String? {
        guard let g = store.activeGroup else { return nil }
        if let p = g.pinnedFiles.first(where: { $0.slot == n }) { return p.name }
        if let p = g.pinnedFolders.first(where: { $0.slot == n }) { return p.name + "/" }
        return "Empty"
    }
}

private struct AboutPane: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsBlock(title: "About") {
                SettingsRow(label: "Version",
                            hint: "Vault 1.0.0",
                            isFirst: true) { EmptyView() }
                SettingsRow(label: "Author", hint: "Suman Pokharel") { EmptyView() }
            }
            Spacer(minLength: 0)
        }
    }
}
