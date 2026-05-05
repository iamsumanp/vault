import Foundation
import AppKit

/// Filesystem search across Desktop / Documents / Downloads. Spotlight
/// (NSMetadataQuery / mdfind) was the first attempt but doesn't reliably
/// index a user's home volume, so we walk directly. Depth-limited to keep
/// latency low; capped at 60 hits and 5000 inspections.
@MainActor
final class SpotlightSearch: ObservableObject {
    @Published private(set) var fileHits: [URL] = []
    @Published private(set) var folderHits: [URL] = []
    @Published private(set) var isSearching: Bool = false

    private var debouncer: DispatchWorkItem?
    private var currentTask: Task<Void, Never>?

    private let hitLimit = 60
    private let scanLimit = 20_000
    private let maxDepth = 6

    nonisolated static let skipDirs: Set<String> = [
        ".git", ".svn", "node_modules", ".build", "DerivedData",
        ".npm", ".cache", ".Trash", "Library", "Applications",
        ".rbenv", ".pyenv",
        ".cargo", ".rustup", ".idea", ".vscode-server",
        ".nvm", ".gradle", "venv", ".venv", "__pycache__", "dist",
        "build", ".next", ".output",
    ]

    /// Bundle-style folder suffixes — descending into these explodes the scan
    /// budget on opaque package contents the user almost certainly didn't
    /// mean to search inside.
    nonisolated static let skipSuffixes: [String] = [
        ".app", ".bundle", ".framework", ".photoslibrary", ".musiclibrary",
        ".tvlibrary", ".aplibrary", ".rcproject", ".fcpbundle", ".xcodeproj",
    ]

    /// Names we skip when "Skip vendor / SDK folders" is enabled. Anything
    /// you didn't author yourself: package-manager caches, cloud SDK installs,
    /// CocoaPods, etc.
    nonisolated static let vendorSkipNames: Set<String> = [
        "Pods", "Carthage", "vendor", "third_party", "third-party",
        "bower_components", "Cellar",
        "google-cloud-sdk", "aws-cli", "azure-cli", "firebase-tools",
        "tarballs",
    ]

    /// Substring fragments that, if found anywhere in a folder name, mark it
    /// vendor-noise. Catches `*-sdk`, `*-cli`, `*_sdk_*`, etc.
    nonisolated static let vendorSubstrings: [String] = [
        "-sdk", "_sdk", "-cli", "_cli",
    ]

    struct SearchOptions {
        var userIgnored: [String] = []
        var skipVendor: Bool = true
        var maxAgeDays: Int? = 365   // nil = no recency filter
    }

    func search(_ text: String, options: SearchOptions = SearchOptions()) {
        debouncer?.cancel()
        currentTask?.cancel()

        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            fileHits = []; folderHits = []; isSearching = false
            return
        }

        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.run(trimmed, options: options) }
        }
        debouncer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }

    private func run(_ text: String, options: SearchOptions) {
        isSearching = true
        let needle = text.lowercased()
        let roots = SpotlightSearch.searchRoots()
        let scanLimit = self.scanLimit
        let hitLimit = self.hitLimit
        let maxDepth = self.maxDepth
        let normalizedIgnored = SpotlightSearch.normalize(options.userIgnored)
        let skipVendor = options.skipVendor
        let cutoffDate: Date? = options.maxAgeDays.map {
            Date().addingTimeInterval(-Double($0) * 86_400)
        }

        currentTask = Task.detached(priority: .userInitiated) {
            var files: [(URL, Int)] = []
            var folders: [(URL, Int)] = []
            var inspected = 0

            for root in roots {
                if Task.isCancelled { break }
                SpotlightSearch.walk(
                    root,
                    depth: 0,
                    maxDepth: maxDepth,
                    needle: needle,
                    parentName: "",
                    files: &files,
                    folders: &folders,
                    inspected: &inspected,
                    scanLimit: scanLimit,
                    userIgnored: normalizedIgnored,
                    skipVendor: skipVendor,
                    cutoffDate: cutoffDate
                )
                // Don't bail when we have hitLimit raw matches — let walk run
                // out (scanLimit caps it). Trimming happens after scoring so
                // the best matches across the whole pool win.
            }

            // Rank by fuzzy score desc, mtime desc as tiebreaker so equally
            // good matches still surface the freshest first. Then trim to
            // the display budget.
            let rankedFiles = files
                .sorted { lhs, rhs in
                    if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                    return Self.mtime(lhs.0) > Self.mtime(rhs.0)
                }
                .prefix(hitLimit)
                .map(\.0)
            let rankedFolders = folders
                .sorted { lhs, rhs in
                    if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                    return Self.mtime(lhs.0) > Self.mtime(rhs.0)
                }
                .prefix(hitLimit)
                .map(\.0)

            await MainActor.run {
                guard !Task.isCancelled else { return }
                self.fileHits = Array(rankedFiles)
                self.folderHits = Array(rankedFolders)
                self.isSearching = false
            }
        }
    }

    nonisolated private static func mtime(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    nonisolated private static func searchRoots() -> [URL] {
        // Single root from $HOME — Desktop, Documents, Downloads, and any
        // custom top-level folders (e.g. ~/files, ~/projects) all get walked
        // in one pass. Library / Applications / bundle dirs are filtered.
        [FileManager.default.homeDirectoryForCurrentUser]
    }

    /// Pair of (name-matches, path-prefixes) computed once per query so we
    /// don't re-parse the user's ignore list at every directory.
    nonisolated private static func normalize(_ entries: [String]) -> (names: Set<String>, prefixes: [String]) {
        var names: Set<String> = []
        var prefixes: [String] = []
        let home = NSHomeDirectory()
        for entry in entries {
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("/") {
                prefixes.append(trimmed)
            } else if trimmed.hasPrefix("~") {
                prefixes.append(home + trimmed.dropFirst())
            } else {
                names.insert(trimmed)
            }
        }
        return (names, prefixes)
    }

    nonisolated private static func hasSkippedSuffix(_ name: String) -> Bool {
        for suffix in skipSuffixes where name.hasSuffix(suffix) {
            return true
        }
        return false
    }

    nonisolated private static func isVendorName(_ name: String) -> Bool {
        if vendorSkipNames.contains(name) { return true }
        let lower = name.lowercased()
        for fragment in vendorSubstrings where lower.contains(fragment) {
            return true
        }
        return false
    }

    nonisolated private static func walk(
        _ url: URL,
        depth: Int,
        maxDepth: Int,
        needle: String,
        parentName: String,
        files: inout [(URL, Int)],
        folders: inout [(URL, Int)],
        inspected: inout Int,
        scanLimit: Int,
        userIgnored: (names: Set<String>, prefixes: [String]),
        skipVendor: Bool,
        cutoffDate: Date?
    ) {
        if depth > maxDepth { return }
        if inspected >= scanLimit { return }
        if Task.isCancelled { return }

        let fm = FileManager.default
        let contents = (try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        for child in contents {
            if Task.isCancelled { return }
            inspected += 1
            if inspected >= scanLimit { return }

            let name = child.lastPathComponent
            if skipDirs.contains(name) { continue }
            if userIgnored.names.contains(name) { continue }
            if skipVendor && isVendorName(name) { continue }
            if hasSkippedSuffix(name) { continue }

            // Path prefix match against user-defined exclusion list.
            let path = child.path
            var skip = false
            for p in userIgnored.prefixes where path.hasPrefix(p) {
                skip = true; break
            }
            if skip { continue }

            let isDir = (try? child.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false

            // Score against parent/name when nested so cross-folder queries
            // like "filetypes/mock" match. At root level (parent is one of
            // the search roots) the parent name carries no signal — skip it.
            let haystack = parentName.isEmpty ? name : parentName + "/" + name
            if let s = FuzzyScorer.score(needle, in: haystack) {
                var include = true
                if let cutoff = cutoffDate {
                    let m = (try? child.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    if m < cutoff { include = false }
                }
                if include {
                    if isDir { folders.append((child, s)) } else { files.append((child, s)) }
                }
            }

            if isDir && depth < maxDepth {
                walk(child, depth: depth + 1, maxDepth: maxDepth, needle: needle,
                     parentName: name,
                     files: &files, folders: &folders,
                     inspected: &inspected, scanLimit: scanLimit,
                     userIgnored: userIgnored, skipVendor: skipVendor, cutoffDate: cutoffDate)
            }
        }
    }
}
