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

        // File is already pre-sorted by frequency descending!
        for line in content.split(separator: "\n") {
            let parts = line.split(separator: "\t")
            guard parts.count >= 3, let freq = Int(parts[2]) else { continue }
            let key = String(parts[0])
            let text = String(parts[1])

            // 1. Exact tone index
            if (exactPhrases[key]?.count ?? 0) < 8 {
                exactPhrases[key, default: []].append((text, freq))
            }

            // 2. Toneless index (for fast toneless continuous typing!)
            let sylParts = key.split(separator: " ")
            let tonelessKey = sylParts.map { stripTone(String($0)) }.joined(separator: " ")
            if (tonelessPhrases[tonelessKey]?.count ?? 0) < 6 {
                if !(tonelessPhrases[tonelessKey]?.contains(where: { $0.0 == text }) ?? false) {
                    tonelessPhrases[tonelessKey, default: []].append((text, freq))
                }
            }

            // 3. Initials shorthand index (e.g. ㄋㄏ -> 你好, ㄊㄨ -> 台灣, ㄅㄎㄑ -> 不客氣)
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
                // Auto-advance to next syllable (supports toneless & initials shorthand!)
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

        // If user is typing an open syllable that forms a valid 1st-tone syllable (and no multi-syllable initials shorthand)
        if !activeSyllable.isEmpty && !activeSyllable.hasExplicitTone {
            let candidateKey = activeSyllable.tonelessString
            let validFirstTone = (charTable[candidateKey] != nil)
            // If only 1 syllable so far and valid 1st tone -> mark 1st tone so user can pick or keep typing
            // If multi-syllable and activeSyllable is a complete valid 1st tone (e.g. ㄊㄞˊ ㄨㄢ + space) -> mark 1st tone
            // If activeSyllable is an invalid 1st-tone stub (e.g. ㄋㄏ initials shorthand) -> directly commit top phrase!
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

    /// Returns true if backspace consumed a composing symbol, false if caller should delete committed text.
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

    /// Commit a chosen candidate and keep any remaining unconsumed syllables in the composing buffer!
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

    // MARK: - Viterbi DP Auto-Selection & Candidate Generation

    func currentCandidates(limit: Int = 36) -> [ZhuyinCandidate] {
        ensureLoaded()
        let syls = allSyllables
        guard !syls.isEmpty else { return [] }

        var results: [ZhuyinCandidate] = []
        var seen: Set<String> = []

        func appendCandidate(_ text: String, consumed: Int) {
            let key = "\(consumed)|\(text)"
            if seen.insert(key).inserted {
                results.append(ZhuyinCandidate(text: text, consumedSyllables: consumed))
            }
        }

        // 1. Viterbi DP Full-Sentence Auto-Selected Candidate (Android Gboard #1 slot!)
        if syls.count >= 2 {
            let dpSentence = viterbiDecode(syls)
            if !dpSentence.isEmpty {
                appendCandidate(dpSentence, consumed: syls.count)
            }
        }

        // 2. Direct full-span phrase matches (exact, toneless, initials)
        if syls.count >= 2 && syls.count <= 4 {
            for (phrase, _) in lookupPhrases(for: syls) {
                appendCandidate(phrase, consumed: syls.count)
            }
        }

        // 3. Prefix multi-syllable phrases starting at syllable 0 (longest first: 4, 3, 2)
        if syls.count >= 2 {
            let maxPrefix = min(4, syls.count)
            for len in stride(from: maxPrefix, through: 2, by: -1) {
                if len == syls.count { continue }
                let span = Array(syls[0..<len])
                for (phrase, _) in lookupPhrases(for: span).prefix(4) {
                    appendCandidate(phrase, consumed: len)
                }
            }
        }

        // 4. Single-character candidates for the first syllable (so user can always pick any exact character!)
        for (ch, _) in lookupChars(for: syls[0]) {
            appendCandidate(ch, consumed: 1)
            if results.count >= limit { break }
        }

        return Array(results.prefix(limit))
    }

    private func viterbiDecode(_ syls: [ZhuyinSyllable]) -> String {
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
                    if let topChar = lookupChars(for: span[0]).first {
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
                    if let topPhrase = lookupPhrases(for: span).first {
                        // Strongly favor coherent multi-character phrases over disjoint single chars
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

    private func lookupPhrases(for span: [ZhuyinSyllable]) -> [(String, Double)] {
        var scored: [(String, Double)] = []
        var seen: Set<String> = []

        let allHaveTone = span.allSatisfy { $0.hasExplicitTone }
        let anyHasTone = span.contains { $0.hasExplicitTone }

        // A. Exact tone match
        if allHaveTone {
            let exactKey = span.map { $0.dictKey }.joined(separator: " ")
            if let matches = exactPhrases[exactKey] {
                for (txt, freq) in matches {
                    if seen.insert(txt).inserted {
                        let boost = Double(userFreq[txt] ?? 0) * 4.0
                        scored.append((txt, log(Double(freq) + 10.0) + 4.5 + boost))
                    }
                }
            }
        }

        // B. Toneless match (works seamlessly for both mixed-tone and toneless fast typing!)
        let tonelessKey = span.map { $0.tonelessString }.joined(separator: " ")
        if let matches = tonelessPhrases[tonelessKey] {
            for (txt, freq) in matches {
                if seen.insert(txt).inserted {
                    let tonePenalty: Double = anyHasTone ? -1.5 : 0.0
                    let boost = Double(userFreq[txt] ?? 0) * 4.0
                    scored.append((txt, log(Double(freq) + 10.0) + tonePenalty + boost))
                }
            }
        }

        // C. Initials shorthand (e.g. ㄋㄏ -> 你好, ㄅㄎㄑ -> 不客氣, ㄊㄨ -> 台灣)
        if span.allSatisfy({ $0.isInitialOnly || ($0.tonelessString.count == 1 && !$0.hasExplicitTone) }) {
            let iniKey = String(span.compactMap { $0.firstSymbol })
            if let matches = initialsPhrases[iniKey] {
                for (txt, freq) in matches {
                    if seen.insert(txt).inserted {
                        let boost = Double(userFreq[txt] ?? 0) * 4.0
                        scored.append((txt, log(Double(freq) + 10.0) - 0.5 + boost))
                    }
                }
            }
        }

        scored.sort { $0.1 > $1.1 }
        return scored
    }

    private func lookupChars(for syl: ZhuyinSyllable) -> [(String, Double)] {
        var rawChars: [String] = []

        if syl.hasExplicitTone {
            rawChars = charTable[syl.dictKey] ?? []
        } else if syl.isInitialOnly, let ini = syl.initial, let quick = Self.initialQuickChars[ini] {
            rawChars = quick
            if let extra = tonelessCharTable[syl.tonelessString] {
                for ch in extra where !rawChars.contains(ch) {
                    rawChars.append(ch)
                }
            }
        } else {
            rawChars = tonelessCharTable[syl.tonelessString] ?? []
        }

        var scored: [(String, Double)] = []
        for (idx, ch) in rawChars.enumerated() {
            let base = max(0.5, 6.2 - Double(idx) * 0.28)
            let boost = Double(userFreq[ch] ?? 0) * 2.5
            scored.append((ch, base + boost))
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

        // Check user learned bigrams (2-char tail, then 1-char tail)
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
