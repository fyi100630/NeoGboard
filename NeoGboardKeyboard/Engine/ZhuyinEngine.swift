import CoreGraphics
import Foundation

struct ZhuyinCandidate: Equatable {
    let text: String
    let consumedSyllables: Int
}

struct ZhuyinSyllable: Equatable {
    var initial: Character?
    var medial: Character?
    var final: Character?
    /// `nil` = toneless/open, `" "` = explicit 1st tone, `"ˊ"`, `"ˇ"`, `"ˋ"`, `"˙"`
    var tone: Character?

    var isEmpty: Bool {
        initial == nil && medial == nil && final == nil
    }

    var hasExplicitTone: Bool {
        tone != nil
    }

    var isInitialOnly: Bool {
        initial != nil && medial == nil && final == nil && tone == nil
    }

    var tonelessString: String {
        var s = ""
        if let i = initial { s.append(i) }
        if let m = medial { s.append(m) }
        if let f = final { s.append(f) }
        return s
    }

    /// Dictionary key representation (1st tone `" "` maps to empty suffix, matching libchewing).
    var dictKey: String {
        var s = tonelessString
        if let t = tone, t != " " {
            s.append(t)
        }
        return s
    }

    /// Display string in the composing preview bar.
    var displayString: String {
        var s = tonelessString
        if let t = tone, t != " " {
            s.append(t)
        }
        return s
    }

    var firstSymbol: Character? {
        initial ?? medial ?? final
    }
}

enum ZhuyinSpaceAction {
    case markedFirstTone
    case commitTopCandidate(String)
    case insertSpace
}

final class ZhuyinEngine {
    static let shared = ZhuyinEngine()

    static let initialsSet: Set<Character> = Set("ㄅㄆㄇㄈㄉㄊㄋㄌㄍㄎㄏㄐㄑㄒㄓㄔㄕㄖㄗㄘㄙ")
    static let medialsSet: Set<Character> = Set("ㄧㄨㄩ")
    static let finalsSet: Set<Character> = Set("ㄚㄛㄜㄝㄞㄟㄠㄡㄢㄣㄤㄥㄦ")
    static let tonesSet: Set<Character> = Set("ˊˇˋ˙")
    static let allZhuyinSet: Set<Character> = initialsSet.union(medialsSet).union(finalsSet).union(tonesSet)

    // Lazily loaded dictionaries (~5 MB RAM total, zero overhead when in English-only mode)
    private var isLoaded = false
    private var charTable: [String: [String]] = [:]
    private var tonelessCharTable: [String: [String]] = [:]
    private var exactPhrases: [String: [(String, Int)]] = [:]
    private var tonelessPhrases: [String: [(String, Int)]] = [:]
    private var initialsPhrases: [String: [(String, Int)]] = [:]

    // User learning (Extension-local UserDefaults, zero App Groups)
    private let userFreqKey = "neogboard.zhuyin.userfreq.v1"
    private let userBigramKey = "neogboard.zhuyin.bigrams.v1"
    private let defaults = UserDefaults.standard
    private var userFreq: [String: Int] = [:]
    private var userBigrams: [String: [String: Int]] = [:]

    // Live composing state
    private var committedSyllables: [ZhuyinSyllable] = []
    private var activeSyllable = ZhuyinSyllable()

    private init() {
        if let saved = defaults.dictionary(forKey: userFreqKey) as? [String: Int] {
            userFreq = saved
        }
        if let savedBi = defaults.dictionary(forKey: userBigramKey) as? [String: [String: Int]] {
            userBigrams = savedBi
        }
    }

    var isComposing: Bool {
        !committedSyllables.isEmpty || !activeSyllable.isEmpty
    }

    var allSyllables: [ZhuyinSyllable] {
        var list = committedSyllables
        if !activeSyllable.isEmpty {
            list.append(activeSyllable)
        }
        return list
    }

    var composingPhoneticText: String {
        allSyllables.map { $0.displayString }.joined(separator: " ")
    }

    func reset() {
        committedSyllables.removeAll()
        activeSyllable = ZhuyinSyllable()
    }

    // MARK: - Lazy Dictionary Loading

    func ensureLoaded() {
        guard !isLoaded else { return }
        isLoaded = true
        loadChars()
        loadPhrases()
    }

    private func loadChars() {
        guard let url = Bundle.main.url(forResource: "zhuyin_chars", withExtension: "tsv")
            ?? Bundle(for: ZhuyinEngine.self).url(forResource: "zhuyin_chars", withExtension: "tsv"),
              let content = try? String(contentsOf: url, encoding: .utf8) else {
            return
        }

        for line in content.split(separator: "\n") {
            let parts = line.split(separator: "\t", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let key = String(parts[0])
            let chars = parts[1].map { String($0) }
            charTable[key] = chars

            let toneless = stripTone(key)
            if tonelessCharTable[toneless] == nil {
                tonelessCharTable[toneless] = Array(chars.prefix(12))
            } else {
                var existing = tonelessCharTable[toneless]!
                for ch in chars.prefix(6) where !existing.contains(ch) {
                    existing.append(ch)
                }
                tonelessCharTable[toneless] = existing
            }
        }
    }

    private func loadPhrases() {
        guard let url = Bundle.main.url(forResource: "zhuyin_phrases", withExtension: "tsv")
            ?? Bundle(for: ZhuyinEngine.self).url(forResource: "zhuyin_phrases", withExtension: "tsv"),
              let content = try? String(contentsOf: url, encoding: .utf8) else {
            return
        }

        for line in content.split(separator: "\n") {
            let parts = line.split(separator: "\t")
            guard parts.count >= 3, let freq = Int(parts[2]) else { continue }
            let key = String(parts[0])
            let text = String(parts[1])

            if (exactPhrases[key]?.count ?? 0) < 8 {
                exactPhrases[key, default: []].append((text, freq))
            }

            let sylParts = key.split(separator: " ")
            let tonelessKey = sylParts.map { stripTone(String($0)) }.joined(separator: " ")
            if (tonelessPhrases[tonelessKey]?.count ?? 0) < 6 {
                if !(tonelessPhrases[tonelessKey]?.contains(where: { $0.0 == text }) ?? false) {
                    tonelessPhrases[tonelessKey, default: []].append((text, freq))
                }
            }

            if freq >= 350 || sylParts.count <= 3 {
                var iniKey = ""
                for s in sylParts {
                    if let first = s.first { iniKey.append(first) }
                }
                if iniKey.count >= 2 && (initialsPhrases[iniKey]?.count ?? 0) < 6 {
                    if !(initialsPhrases[iniKey]?.contains(where: { $0.0 == text }) ?? false) {
                        initialsPhrases[iniKey, default: []].append((text, freq))
                    }
                }
            }
        }
    }

    private func stripTone(_ syl: String) -> String {
        var s = syl
        while let last = s.last, Self.tonesSet.contains(last) {
            s.removeLast()
        }
        return s
    }

    // MARK: - Input State Machine (Android Gboard Zhuyin Behavior)

    func inputSymbol(_ ch: Character) {
        ensureLoaded()

        if Self.tonesSet.contains(ch) {
            if !activeSyllable.isEmpty {
                activeSyllable.tone = ch
                committedSyllables.append(activeSyllable)
                activeSyllable = ZhuyinSyllable()
            } else if !committedSyllables.isEmpty {
                var last = committedSyllables.removeLast()
                last.tone = ch
                committedSyllables.append(last)
            }
            return
        }

        if Self.initialsSet.contains(ch) {
            if !activeSyllable.isEmpty {
                committedSyllables.append(activeSyllable)
                activeSyllable = ZhuyinSyllable()
            }
            activeSyllable.initial = ch
            return
        }

        if Self.medialsSet.contains(ch) {
            if activeSyllable.medial != nil || activeSyllable.final != nil {
                committedSyllables.append(activeSyllable)
                activeSyllable = ZhuyinSyllable()
            }
            activeSyllable.medial = ch
            return
        }

        if Self.finalsSet.contains(ch) {
            if activeSyllable.final != nil {
                committedSyllables.append(activeSyllable)
                activeSyllable = ZhuyinSyllable()
            }
            activeSyllable.final = ch
            return
        }
    }

    func handleSpace() -> ZhuyinSpaceAction {
        ensureLoaded()
        guard isComposing else { return .insertSpace }

        if !activeSyllable.isEmpty && !activeSyllable.hasExplicitTone {
            let candidateKey = activeSyllable.tonelessString
            let validFirstTone = (charTable[candidateKey] != nil)
            if validFirstTone && !activeSyllable.isInitialOnly {
                activeSyllable.tone = " "
                committedSyllables.append(activeSyllable)
                activeSyllable = ZhuyinSyllable()
                return .markedFirstTone
            }
        }

        let candidates = currentCandidates()
        let commitText = candidates.first?.text ?? composingPhoneticText
        reset()
        return .commitTopCandidate(commitText)
    }

    func handleBackspace() -> Bool {
        guard isComposing else { return false }

        if activeSyllable.isEmpty, let last = committedSyllables.popLast() {
            activeSyllable = last
        }

        if activeSyllable.tone != nil {
            activeSyllable.tone = nil
        } else if activeSyllable.final != nil {
            activeSyllable.final = nil
        } else if activeSyllable.medial != nil {
            activeSyllable.medial = nil
        } else if activeSyllable.initial != nil {
            activeSyllable.initial = nil
        }
        return true
    }

    func selectCandidate(_ candidate: ZhuyinCandidate, previousText: String?) -> String {
        let all = allSyllables
        let remainingCount = max(0, all.count - candidate.consumedSyllables)
        if remainingCount == 0 {
            reset()
        } else {
            let tail = Array(all.suffix(remainingCount))
            if let last = tail.last, !last.hasExplicitTone {
                committedSyllables = Array(tail.dropLast())
                activeSyllable = last
            } else {
                committedSyllables = tail
                activeSyllable = ZhuyinSyllable()
            }
        }

        learn(phrase: candidate.text, previousText: previousText)
        return candidate.text
    }

    // MARK: - Android Gboard Chinese Typo Correction Tables (41-Key Spatial + Taiwan Fuzzy Phonetics)

    private static let zhuyin41Coords: [Character: CGPoint] = {
        let rows: [[Character]] = [
            ["ㄅ", "ㄉ", "ˇ", "ˋ", "ㄓ", "ˊ", "˙", "ㄚ", "ㄞ", "ㄢ", "ㄦ"],
            ["ㄆ", "ㄊ", "ㄍ", "ㄐ", "ㄔ", "ㄗ", "ㄧ", "ㄛ", "ㄟ", "ㄣ"],
            ["ㄇ", "ㄋ", "ㄎ", "ㄑ", "ㄕ", "ㄘ", "ㄨ", "ㄜ", "ㄠ", "ㄤ"],
            ["ㄈ", "ㄌ", "ㄏ", "ㄒ", "ㄖ", "ㄙ", "ㄩ", "ㄝ", "ㄡ", "ㄥ"]
        ]
        var map: [Character: CGPoint] = [:]
        for (r, row) in rows.enumerated() {
            for (c, ch) in row.enumerated() {
                map[ch] = CGPoint(x: CGFloat(c), y: CGFloat(r))
            }
        }
        return map
    }()

    /// Precomputed physically adjacent same-category keys on the 41-key layout (distance <= 1.42)
    private static let spatialNeighbors: [Character: [Character]] = {
        var result: [Character: [Character]] = [:]
        let groups: [Set<Character>] = [initialsSet, medialsSet, finalsSet]
        for group in groups {
            for a in group {
                guard let pa = zhuyin41Coords[a] else { continue }
                var close: [(Character, CGFloat)] = []
                for b in group where b != a {
                    guard let pb = zhuyin41Coords[b] else { continue }
                    let d = hypot(pa.x - pb.x, pa.y - pb.y)
                    if d <= 1.45 {
                        close.append((b, d))
                    }
                }
                close.sort { $0.1 < $1.1 }
                result[a] = close.map { $0.0 }
            }
        }
        return result
    }()

    /// Classic Taiwanese fuzzy phonetic confusion pairs (Android Gboard fuzzy Zhuyin)
    private static let fuzzyMap: [Character: [Character]] = [
        "ㄓ": ["ㄗ"], "ㄗ": ["ㄓ"],
        "ㄔ": ["ㄘ"], "ㄘ": ["ㄔ"],
        "ㄕ": ["ㄙ"], "ㄙ": ["ㄕ"],
        "ㄋ": ["ㄌ"], "ㄌ": ["ㄋ"],
        "ㄈ": ["ㄏ"], "ㄏ": ["ㄈ"],
        "ㄢ": ["ㄤ", "ㄣ"], "ㄤ": ["ㄢ", "ㄥ"],
        "ㄣ": ["ㄥ", "ㄢ"], "ㄥ": ["ㄣ", "ㄤ"],
        "ㄛ": ["ㄜ"], "ㄜ": ["ㄛ"],
        "ㄝ": ["ㄟ"], "ㄟ": ["ㄝ"]
    ]

    /// Generates repaired toneless syllable variants (fuzzy phonetics + invalid-combo fix + 41-key neighbor repair)
    /// Returns `(tonelessVariant, penalty)` sorted by smallest penalty first.
    private func typoVariants(for syl: ZhuyinSyllable) -> [(String, Double)] {
        let base = syl.tonelessString
        guard !base.isEmpty else { return [] }

        var out: [(String, Double)] = []
        var seen: Set<String> = [base]

        func consider(_ ini: Character?, _ med: Character?, _ fin: Character?, penalty: Double) {
            var s = ""
            if let i = ini { s.append(i) }
            if let m = med { s.append(m) }
            if let f = fin { s.append(f) }
            guard !s.isEmpty, tonelessCharTable[s] != nil, seen.insert(s).inserted else { return }
            out.append((s, penalty))
        }

        // 1. Invalid combination instant repair (e.g., ㄐㄨ -> ㄐㄩ, ㄑㄨ -> ㄑㄩ, ㄒㄨ -> ㄒㄩ, ㄓㄧ -> ㄓ)
        if let ini = syl.initial {
            if "ㄐㄑㄒ".contains(ini) && syl.medial == "ㄨ" {
                consider(ini, "ㄩ", syl.final, penalty: 1.0)
            }
            if "ㄅㄆㄇㄈㄉㄊㄍㄎㄏ".contains(ini) && syl.medial == "ㄩ" {
                consider(ini, "ㄧ", syl.final, penalty: 1.2)
                consider(ini, "ㄨ", syl.final, penalty: 1.4)
            }
            if "ㄓㄔㄕㄖㄗㄘㄙ".contains(ini) && syl.medial == "ㄧ" {
                consider(ini, nil, syl.final, penalty: 1.2)
                consider(ini, "ㄨ", syl.final, penalty: 1.6)
            }
        }

        // 2. Taiwan Fuzzy Phonetics (ㄣ↔ㄥ, ㄢ↔ㄤ, ㄓ↔ㄗ, ㄔ↔ㄘ, ㄕ↔ㄙ, ㄋ↔ㄌ, ㄈ↔ㄏ, ㄛ↔ㄜ)
        if let fin = syl.final, let fuzzFins = Self.fuzzyMap[fin] {
            for ff in fuzzFins {
                consider(syl.initial, syl.medial, ff, penalty: 1.7)
            }
        }
        if let ini = syl.initial, let fuzzInis = Self.fuzzyMap[ini] {
            for fi in fuzzInis {
                consider(fi, syl.medial, syl.final, penalty: 1.9)
            }
        }

        // 3. 41-Key Spatial Neighbor Key Repairs (single-key adjacent slip!)
        if let fin = syl.final, let neighbors = Self.spatialNeighbors[fin] {
            for nf in neighbors {
                consider(syl.initial, syl.medial, nf, penalty: 2.3)
            }
        }
        if let med = syl.medial, let neighbors = Self.spatialNeighbors[med] {
            for nm in neighbors {
                consider(syl.initial, nm, syl.final, penalty: 2.3)
            }
        }
        if let ini = syl.initial, let neighbors = Self.spatialNeighbors[ini] {
            for ni in neighbors {
                consider(ni, syl.medial, syl.final, penalty: 2.6)
            }
        }

        // 4. Dropped or extra medial/final repair if syllable itself is invalid
        if tonelessCharTable[base] == nil {
            if syl.medial != nil && syl.final != nil {
                consider(syl.initial, nil, syl.final, penalty: 2.8)
                consider(syl.initial, syl.medial, nil, penalty: 2.8)
            }
        }

        out.sort { $0.1 < $1.1 }
        return Array(out.prefix(8))
    }

    // MARK: - Viterbi DP Auto-Selection & Candidate Generation (with Chinese Typo Correction!)

    func currentCandidates(limit: Int = 40) -> [ZhuyinCandidate] {
        ensureLoaded()
        let syls = allSyllables
        guard !syls.isEmpty else { return [] }

        let autoCorrect = KeyboardSettings.shared.data.autoCorrectEnabled

        var results: [ZhuyinCandidate] = []
        var seen: Set<String> = []

        func appendCandidate(_ text: String, consumed: Int) {
            let key = "\(consumed)|\(text)"
            if seen.insert(key).inserted {
                results.append(ZhuyinCandidate(text: text, consumedSyllables: consumed))
            }
        }

        // 1. Viterbi DP Full-Sentence Auto-Selected Candidate (with typo correction!)
        if syls.count >= 2 {
            let dpSentence = viterbiDecode(syls, autoCorrect: autoCorrect)
            if !dpSentence.isEmpty {
                appendCandidate(dpSentence, consumed: syls.count)
            }
        }

        // 2. Direct full-span phrase matches (exact + wrong-tone + fuzzy + 41-key neighbor repair)
        if syls.count >= 2 && syls.count <= 4 {
            for (phrase, _) in lookupPhrases(for: syls, autoCorrect: autoCorrect) {
                appendCandidate(phrase, consumed: syls.count)
            }
        }

        // 3. Prefix multi-syllable phrases starting at syllable 0 (longest first)
        if syls.count >= 2 {
            let maxPrefix = min(4, syls.count)
            for len in stride(from: maxPrefix, through: 2, by: -1) {
                if len == syls.count { continue }
                let span = Array(syls[0..<len])
                for (phrase, _) in lookupPhrases(for: span, autoCorrect: autoCorrect).prefix(4) {
                    appendCandidate(phrase, consumed: len)
                }
            }
        }

        // 4. Single-character candidates for the first syllable (including typo-repaired fallback if invalid!)
        for (ch, _) in lookupChars(for: syls[0], autoCorrect: autoCorrect) {
            appendCandidate(ch, consumed: 1)
            if results.count >= limit { break }
        }

        return Array(results.prefix(limit))
    }

    private func viterbiDecode(_ syls: [ZhuyinSyllable], autoCorrect: Bool) -> String {
        let n = syls.count
        var bestScore = Array(repeating: -1e9, count: n + 1)
        var bestText = Array(repeating: "", count: n + 1)
        bestScore[0] = 0.0

        for i in 1...n {
            let maxLen = min(4, i)
            for len in 1...maxLen {
                let start = i - len
                let span = Array(syls[start..<i])

                if len == 1 {
                    if let topChar = lookupChars(for: span[0], autoCorrect: autoCorrect).first {
                        let candScore = bestScore[start] + topChar.1
                        if candScore > bestScore[i] {
                            bestScore[i] = candScore
                            bestText[i] = bestText[start] + topChar.0
                        }
                    } else {
                        let fallback = span[0].displayString
                        let candScore = bestScore[start] - 5.0
                        if candScore > bestScore[i] {
                            bestScore[i] = candScore
                            bestText[i] = bestText[start] + fallback
                        }
                    }
                } else {
                    if let topPhrase = lookupPhrases(for: span, autoCorrect: autoCorrect).first {
                        let bonus = Double(len) * 7.5
                        let candScore = bestScore[start] + topPhrase.1 + bonus
                        if candScore > bestScore[i] {
                            bestScore[i] = candScore
                            bestText[i] = bestText[start] + topPhrase.0
                        }
                    }
                }
            }
        }

        return bestText[n]
    }

    private func lookupPhrases(for span: [ZhuyinSyllable], autoCorrect: Bool) -> [(String, Double)] {
        var scored: [(String, Double)] = []
        var seen: Set<String> = []

        func addMatches(_ matches: [(String, Int)]?, bonus: Double) {
            guard let matches = matches else { return }
            for (txt, freq) in matches {
                if seen.insert(txt).inserted {
                    let boost = Double(userFreq[txt] ?? 0) * 4.0
                    scored.append((txt, log(Double(freq) + 10.0) + bonus + boost))
                }
            }
        }

        let allHaveTone = span.allSatisfy { $0.hasExplicitTone }
        let anyHasTone = span.contains { $0.hasExplicitTone }

        // A. Exact tone match (highest priority!)
        if allHaveTone {
            let exactKey = span.map { $0.dictKey }.joined(separator: " ")
            addMatches(exactPhrases[exactKey], bonus: 5.0)
        }

        // B. Toneless match (handles both toneless fast typing AND wrong-tone correction like ㄊㄞˇ ㄨㄢ -> 台灣!)
        let baseTonelessParts = span.map { $0.tonelessString }
        let tonelessKey = baseTonelessParts.joined(separator: " ")
        if autoCorrect || !anyHasTone {
            let tonePenalty: Double = anyHasTone ? -1.4 : 0.5
            addMatches(tonelessPhrases[tonelessKey], bonus: tonePenalty)
        }

        // C. Initials shorthand (e.g. ㄋㄏ -> 你好, ㄅㄎㄑ -> 不客氣, ㄊㄨ -> 台灣)
        if span.allSatisfy({ $0.isInitialOnly || ($0.tonelessString.count == 1 && !$0.hasExplicitTone) }) {
            let iniKey = String(span.compactMap { $0.firstSymbol })
            addMatches(initialsPhrases[iniKey], bonus: -0.4)
        }

        // D. Android Gboard Chinese Typo Correction: Fuzzy Phonetics + 41-Key Spatial Neighbor Substitution!
        // Substitute 1 syllable at a time with its fuzzy/adjacent variants (ultra-fast: <= 20 hash lookups)
        if autoCorrect {
            let hasStrongExact = scored.contains { $0.1 > 13.5 }
            if !hasStrongExact {
                for pos in 0..<span.count {
                    let variants = typoVariants(for: span[pos])
                    guard !variants.isEmpty else { continue }
                    var mutableParts = baseTonelessParts
                    for (variantToneless, penalty) in variants {
                        mutableParts[pos] = variantToneless
                        let repairedKey = mutableParts.joined(separator: " ")
                        if let matches = tonelessPhrases[repairedKey] {
                            // Reward if exact tone also matches!
                            var bonus = -penalty - (anyHasTone ? 0.8 : 0.3)
                            if allHaveTone {
                                var exactMut = span.map { $0.dictKey }
                                let t = span[pos].tone
                                exactMut[pos] = variantToneless + ((t != nil && t != " ") ? String(t!) : "")
                                if exactPhrases[exactMut.joined(separator: " ")] != nil {
                                    bonus += 1.6
                                }
                            }
                            addMatches(matches, bonus: bonus)
                        }
                    }
                }
            }
        }

        scored.sort { $0.1 > $1.1 }
        return scored
    }

    private func lookupChars(for syl: ZhuyinSyllable, autoCorrect: Bool) -> [(String, Double)] {
        var scored: [(String, Double)] = []
        var seen: Set<String> = []

        func addChars(_ chars: [String], offsetPenalty: Double) {
            for (idx, ch) in chars.enumerated() {
                if seen.insert(ch).inserted {
                    let base = max(0.3, 6.2 - Double(idx) * 0.28) - offsetPenalty
                    let boost = Double(userFreq[ch] ?? 0) * 2.5
                    scored.append((ch, base + boost))
                }
            }
        }

        if syl.hasExplicitTone {
            if let exact = charTable[syl.dictKey] {
                addChars(exact, offsetPenalty: 0.0)
            }
            // If exact tone returned nothing (or few), offer wrong-tone repairs
            if autoCorrect && scored.count < 3, let toneless = tonelessCharTable[syl.tonelessString] {
                addChars(Array(toneless.prefix(8)), offsetPenalty: 2.2)
            }
        } else if syl.isInitialOnly, let ini = syl.initial, let quick = Self.initialQuickChars[ini] {
            addChars(quick, offsetPenalty: 0.0)
            if let extra = tonelessCharTable[syl.tonelessString] {
                addChars(extra, offsetPenalty: 0.6)
            }
        } else if let toneless = tonelessCharTable[syl.tonelessString] {
            addChars(toneless, offsetPenalty: 0.0)
        }

        // Invalid syllable auto-repair (e.g. ㄨㄜˇ -> 我, ㄐㄨˊ -> 覺, ㄋㄨˇ -> 你)
        if autoCorrect && scored.isEmpty {
            for (variantToneless, penalty) in typoVariants(for: syl).prefix(4) {
                if syl.hasExplicitTone {
                    let t = syl.tone
                    let exactKey = variantToneless + ((t != nil && t != " ") ? String(t!) : "")
                    if let exact = charTable[exactKey] {
                        addChars(Array(exact.prefix(6)), offsetPenalty: penalty)
                        continue
                    }
                }
                if let fallback = tonelessCharTable[variantToneless] {
                    addChars(Array(fallback.prefix(5)), offsetPenalty: penalty + 0.8)
                }
            }
        }

        scored.sort { $0.1 > $1.1 }
        return scored
    }

    // MARK: - Learning & Next-Phrase Associations

    func learn(phrase: String, previousText: String?) {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 8 else { return }

        userFreq[trimmed, default: 0] = min((userFreq[trimmed] ?? 0) + 1, 50)
        if userFreq.count > 500 {
            let top = userFreq.sorted { $0.value > $1.value }.prefix(400)
            userFreq = Dictionary(uniqueKeysWithValues: top.map { ($0.key, $0.value) })
        }
        defaults.set(userFreq, forKey: userFreqKey)

        if let prev = previousText?.trimmingCharacters(in: .whitespacesAndNewlines), !prev.isEmpty {
            let key = String(prev.suffix(2))
            var nextMap = userBigrams[key] ?? [:]
            nextMap[trimmed, default: 0] += 1
            if nextMap.count > 8 {
                let top = nextMap.sorted { $0.value > $1.value }.prefix(6)
                nextMap = Dictionary(uniqueKeysWithValues: top.map { ($0.key, $0.value) })
            }
            userBigrams[key] = nextMap
            if userBigrams.count > 200 {
                let keepKeys = Array(userBigrams.keys.prefix(150))
                userBigrams = userBigrams.filter { keepKeys.contains($0.key) }
            }
            defaults.set(userBigrams, forKey: userBigramKey)
        }
    }

    func nextPhrasePredictions(after committedText: String, limit: Int = 8) -> [String] {
        let trimmed = committedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var results: [String] = []
        var seen: Set<String> = []

        for suffixLen in [2, 1] where trimmed.count >= suffixLen {
            let key = String(trimmed.suffix(suffixLen))
            if let map = userBigrams[key] {
                for (w, _) in map.sorted(by: { $0.value > $1.value }) {
                    if seen.insert(w).inserted {
                        results.append(w)
                        if results.count >= limit { return results }
                    }
                }
            }
            if let builtIn = Self.builtInAssociations[key] {
                for w in builtIn {
                    if seen.insert(w).inserted {
                        results.append(w)
                        if results.count >= limit { return results }
                    }
                }
            }
        }

        return results
    }

    private static let initialQuickChars: [Character: [String]] = [
        "ㄅ": ["不", "把", "被", "比", "吧", "本", "幫", "邊"],
        "ㄆ": ["怕", "跑", "拍", "配", "朋", "平", "片", "排"],
        "ㄇ": ["沒", "嗎", "們", "買", "忙", "慢", "明", "每"],
        "ㄈ": ["放", "發", "分", "方", "非", "飯", "飛", "費"],
        "ㄉ": ["的", "都", "對", "到", "大", "但", "得", "等"],
        "ㄊ": ["他", "她", "太", "台", "聽", "天", "同", "頭"],
        "ㄋ": ["你", "那", "呢", "能", "拿", "年", "難", "內"],
        "ㄌ": ["了", "來", "裡", "兩", "老", "累", "聊", "路"],
        "ㄍ": ["個", "給", "跟", "過", "高", "剛", "該", "關"],
        "ㄎ": ["看", "可", "快", "開", "靠", "塊", "課", "空"],
        "ㄏ": ["好", "很", "會", "還", "和", "回", "喝", "話"],
        "ㄐ": ["就", "家", "叫", "見", "覺", "幾", "今", "加"],
        "ㄑ": ["去", "起", "請", "前", "錢", "全", "氣", "超"],
        "ㄒ": ["想", "小", "下", "先", "寫", "喜", "謝", "新"],
        "ㄓ": ["知", "這", "真", "只", "中", "找", "著", "做"],
        "ㄔ": ["吃", "出", "超", "長", "常", "車", "差", "穿"],
        "ㄕ": ["是", "說", "上", "時", "誰", "手", "少", "睡"],
        "ㄖ": ["人", "讓", "如", "日", "熱", "認", "然", "肉"],
        "ㄗ": ["在", "怎", "做", "再", "自", "走", "最", "早"],
        "ㄘ": ["才", "從", "次", "錯", "餐", "猜", "草", "菜"],
        "ㄙ": ["所", "算", "送", "死", "四", "歲", "三", "思"]
    ]

    private static let builtInAssociations: [String: [String]] = [
        "我": ["想要", "覺得", "知道", "可以", "真的", "先", "今天"],
        "你": ["好", "覺得", "可以", "要", "現在", "今天", "知道"],
        "謝": ["謝", "謝你", "謝大家"],
        "謝謝": ["你", "大家", "幫忙", "啦", "提醒"],
        "早安": ["你好", "今天", "加油", "吃早餐了嗎"],
        "晚安": ["好夢", "明天見", "早點睡"],
        "今天": ["天氣", "晚上", "要", "好累", "有空嗎", "去"],
        "明天": ["見", "要", "早上", "有空嗎", "再說"],
        "現在": ["在", "可以", "有空", "準備", "要"],
        "真的": ["假的", "很好", "嗎", "超讚", "可以", "謝謝"],
        "沒有": ["問題", "關係", "辦法", "時間", "喔"],
        "沒關係": ["不用客氣", "下次注意", "沒事"],
        "不好意思": ["請問", "打擾了", "麻煩你", "剛剛"],
        "台灣": ["台北", "人", "美食", "天氣", "加油"],
        "台北": ["車站", "天氣", "美食", "101"],
        "可以": ["嗎", "喔", "幫忙", "直接", "一起"],
        "怎麼": ["了", "辦", "樣", "會", "說"],
        "什麼": ["時候", "意思", "東西", "事", "好吃"]
    ]
}
