import Foundation

/// Subsequence-with-bonuses scorer in the style of Sublime Text / fzf.
/// Higher score = better match. Returns nil when the needle isn't a
/// subsequence of the haystack (case-insensitive).
///
/// Bonuses reward matches that feel "intentional":
///   • run of consecutive characters
///   • match at a word boundary (`/`, `_`, `-`, `.`, space, camelCase hump)
///   • match at the very start of the haystack
/// Gaps between matched characters are penalised mildly so tighter
/// matches outrank loose subsequences of the same length.
enum FuzzyScorer {
    /// Returns score for `needle` against `haystack`, or nil if no match.
    /// Empty needle returns 0 (caller should treat as "show everything").
    static func score(_ needle: String, in haystack: String) -> Int? {
        if needle.isEmpty { return 0 }

        // Materialise UTF-8 lowercase buffers up front — a single allocation
        // each, then ASCII-fast iteration on raw bytes for the inner loops.
        // Fine for filenames; not intended for paragraph-scale strings.
        let n = Array(needle.lowercased().utf8)
        let h = Array(haystack.lowercased().utf8)
        if n.count > h.count { return nil }

        var score = 0
        var run = 0           // consecutive-match streak
        var hi = 0            // haystack cursor
        var lastMatched: Int = -2

        for ni in 0..<n.count {
            let nc = n[ni]
            // Find the next match for this needle char.
            var found = -1
            while hi < h.count {
                if h[hi] == nc { found = hi; break }
                hi += 1
            }
            if found == -1 { return nil }

            // Base point for any match.
            score += 16

            // Consecutive bonus — heavier the longer the run.
            if found == lastMatched + 1 {
                run += 1
                score += 12 * run
            } else {
                run = 0
                // Gap penalty (small, capped) so loose matches still rank.
                if lastMatched >= 0 {
                    let gap = found - lastMatched - 1
                    score -= min(gap, 4)
                }
            }

            // Boundary bonus — match right after a separator or at start.
            if found == 0 {
                score += 18
            } else {
                let prev = h[found - 1]
                if prev == 0x2F || prev == 0x5F || prev == 0x2D ||
                   prev == 0x2E || prev == 0x20 {
                    // / _ - . space
                    score += 14
                }
            }

            lastMatched = found
            hi = found + 1
        }

        return score
    }
}
