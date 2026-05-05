import Foundation

// MARK: - Group / pinned items / smart folders / frecent

struct VaultGroup: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var appContextApps: [String]   // bundle identifiers
    var pinnedFiles: [PinnedItem]
    var pinnedFolders: [PinnedItem]
    var smartFolders: [SmartFolder]

    static let defaultGroups: [VaultGroup] = [
        VaultGroup(id: "work", name: "Work", appContextApps: [], pinnedFiles: [], pinnedFolders: [], smartFolders: SmartFolder.builtIns),
        VaultGroup(id: "personal", name: "Personal", appContextApps: [], pinnedFiles: [], pinnedFolders: [], smartFolders: SmartFolder.builtIns)
    ]
}

struct PinnedItem: Codable, Identifiable, Equatable, Hashable {
    var id: String = UUID().uuidString
    var path: String
    var slot: Int?     // 1...9 or nil

    var url: URL { URL(fileURLWithPath: path) }
    var name: String { url.lastPathComponent }
    var displayDir: String {
        let parent = url.deletingLastPathComponent().path
        let home = NSHomeDirectory()
        if parent.hasPrefix(home) { return "~" + parent.dropFirst(home.count) }
        return parent
    }
}

struct SmartFolder: Codable, Identifiable, Equatable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var rule: SmartRule

    static let builtIns: [SmartFolder] = [
        SmartFolder(id: "modified-today", name: "Modified today", rule: .modifiedWithin(hours: 24)),
        SmartFolder(id: "downloads-recent", name: "Downloaded recently", rule: .modifiedInDownloads(hours: 48)),
        SmartFolder(id: "recently-opened", name: "Recently opened", rule: .recentlyOpened),
    ]
}

enum SmartRule: Codable, Equatable, Hashable {
    case modifiedWithin(hours: Int)
    case modifiedInDownloads(hours: Int)
    case inCurrentProject
    case largeInPinned(megabytes: Int)
    case recentlyOpened
    case nameContains(String)
    case extensionIs(String)
    case sizeOver(megabytes: Int)
    case pathContains(String)
}

struct FrecentEntry: Codable, Identifiable, Equatable {
    var id: String { path }
    var path: String
    var opens: Int
    var lastOpened: Date

    /// Score = opens × exp(-Δdays / 3.0).  Half-life ~ 3 days × ln(2).
    func score(now: Date = Date()) -> Double {
        let days = max(0, now.timeIntervalSince(lastOpened) / 86_400)
        return Double(opens) * exp(-days / 3.0)
    }
}

enum ThemeMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

enum AccentChoice: String, Codable, CaseIterable, Identifiable {
    case system, indigo, blue, pink, orange, green, mono, custom
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .indigo: return "Indigo"
        case .blue: return "Blue"
        case .pink: return "Pink"
        case .orange: return "Orange"
        case .green: return "Green"
        case .mono: return "Mono"
        case .custom: return "Custom"
        }
    }
}

struct VaultSettings: Codable, Equatable {
    var launchAtLogin: Bool = false
    var showLabel: Bool = true
    var openHotkey: String = "ctrl+space"
    var frecentEnabled: Bool = true
    var frecentMaxItems: Int = 6
    var panelWidth: Double = 380
    var density: DensityMode = .comfortable
    var appContextEnabled: Bool = false
    var theme: ThemeMode = .system
    var accent: AccentChoice = .system
    var customAccentHex: String = "#5E5CE6"

    /// Folder names or path prefixes to skip during file search.
    /// Bare names ("node_modules") match any folder with that name anywhere.
    /// Entries starting with "/" or "~" are treated as path-prefix exclusions
    /// ("~/Downloads/google-cloud-sdk" excludes that whole subtree).
    var searchIgnored: [String] = []

    /// Skip common vendor / SDK / package-manager install dirs (Cellar, Pods,
    /// google-cloud-sdk, bower_components, vendor, …). Default ON.
    var searchSkipVendor: Bool = true

    /// Restrict search results to files modified within `searchMaxAgeDays`.
    /// Strips out installed-once-never-touched noise. Default ON.
    var searchOnlyRecent: Bool = true
    var searchMaxAgeDays: Int = 365

    init() {}

    /// Lenient decoder — missing keys fall back to the default initializer's
    /// values, so older config files still load when we add fields.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        launchAtLogin = (try? c.decode(Bool.self, forKey: .launchAtLogin)) ?? false
        showLabel = (try? c.decode(Bool.self, forKey: .showLabel)) ?? true
        openHotkey = (try? c.decode(String.self, forKey: .openHotkey)) ?? "ctrl+space"
        frecentEnabled = (try? c.decode(Bool.self, forKey: .frecentEnabled)) ?? true
        frecentMaxItems = (try? c.decode(Int.self, forKey: .frecentMaxItems)) ?? 6
        panelWidth = (try? c.decode(Double.self, forKey: .panelWidth)) ?? 380
        density = (try? c.decode(DensityMode.self, forKey: .density)) ?? .comfortable
        appContextEnabled = (try? c.decode(Bool.self, forKey: .appContextEnabled)) ?? false
        theme = (try? c.decode(ThemeMode.self, forKey: .theme)) ?? .system
        accent = (try? c.decode(AccentChoice.self, forKey: .accent)) ?? .system
        customAccentHex = (try? c.decode(String.self, forKey: .customAccentHex)) ?? "#5E5CE6"
        searchIgnored = (try? c.decode([String].self, forKey: .searchIgnored)) ?? []
        searchSkipVendor = (try? c.decode(Bool.self, forKey: .searchSkipVendor)) ?? true
        searchOnlyRecent = (try? c.decode(Bool.self, forKey: .searchOnlyRecent)) ?? true
        searchMaxAgeDays = (try? c.decode(Int.self, forKey: .searchMaxAgeDays)) ?? 365
    }
}

struct VaultConfig: Codable, Equatable {
    var groups: [VaultGroup] = VaultGroup.defaultGroups
    var activeGroupID: String = "work"
    var frecent: [FrecentEntry] = []
    var settings: VaultSettings = .init()
}

// MARK: - File type classification

enum FileTypeBadge: String {
    case pdf = "PDF"
    case fig = "FIG"
    case xls = "XLS"
    case md = "MD"
    case img = "IMG"
    case ts = "TS"
    case other

    static func from(extension ext: String) -> FileTypeBadge {
        switch ext.lowercased() {
        case "pdf": return .pdf
        case "fig", "sketch": return .fig
        case "xls", "xlsx", "csv", "numbers": return .xls
        case "md", "markdown", "mdx", "txt": return .md
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "tiff", "bmp", "svg": return .img
        case "ts", "tsx", "js", "jsx", "swift", "py", "rb", "go", "rs", "c", "h", "cpp", "java", "kt": return .ts
        default: return .other
        }
    }

    var label: String {
        if case .other = self { return "" }
        return rawValue
    }
}
