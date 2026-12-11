import CoreGraphics
import Foundation

struct AutoCorrectResult {
    /// Display candidates for the 3-slot Android Gboard strip (center slot = index 1 when 3 items, or index 0).
    let stripItems: [String]
    /// Index of the primary auto-correct candidate in `stripItems` (bolded/highlighted).
    let primaryIndex: Int?
    /// If non-nil and user presses Space / Punctuation, replace the typed word with this string.
    let autoCommitWord: String?
}

final class WordDictionary {
    static let shared = WordDictionary()

    private let learnedKey = "neogboard.learned.words.v2"
    private let learnedBigramsKey = "neogboard.learned.bigrams.v1"
    private let defaults = UserDefaults.standard

    private(set) var baseWords: [String] = []
    private var wordSet: Set<String> = []
    private var frequencyRank: [String: Int] = [:]
    private var learnedCounts: [String: Int] = [:]
    private var learnedBigrams: [String: [String: Int]] = [:]

    private init() {
        baseWords = Self.builtInWordList
        for (idx, word) in baseWords.enumerated() {
            if frequencyRank[word] == nil {
                frequencyRank[word] = idx
                wordSet.insert(word)
            }
        }
        if let saved = defaults.dictionary(forKey: learnedKey) as? [String: Int] {
            learnedCounts = saved
        }
        if let savedBi = defaults.dictionary(forKey: learnedBigramsKey) as? [String: [String: Int]] {
            learnedBigrams = savedBi
        }
    }

    var allWords: [String] {
        var combined = baseWords
        for word in learnedCounts.keys where frequencyRank[word] == nil {
            combined.append(word)
        }
        return combined
    }

    func containsExact(_ word: String) -> Bool {
        let lower = word.lowercased()
        return wordSet.contains(lower) || (learnedCounts[lower] ?? 0) >= 2
    }

    func rank(for word: String) -> Int {
        let lower = word.lowercased()
        if let learned = learnedCounts[lower], learned > 0 {
            return max(0, (frequencyRank[lower] ?? 1500) - min(learned * 80, 1300))
        }
        return frequencyRank[lower] ?? 5000
    }

    func learn(word: String, previousWord: String? = nil) {
        let cleaned = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard cleaned.count >= 2, cleaned.count <= 24 else { return }
        guard cleaned.allSatisfy({ $0.isLetter || $0 == "'" }) else { return }

        learnedCounts[cleaned, default: 0] += 1
        if learnedCounts.count > 600 {
            let sorted = learnedCounts.sorted { $0.value > $1.value }
            learnedCounts = Dictionary(uniqueKeysWithValues: sorted.prefix(450).map { ($0.key, $0.value) })
        }
        defaults.set(learnedCounts, forKey: learnedKey)

        if let prev = previousWord?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           prev.count >= 1, prev.allSatisfy({ $0.isLetter || $0 == "'" }) {
            var nextMap = learnedBigrams[prev] ?? [:]
            nextMap[cleaned, default: 0] += 1
            if nextMap.count > 12 {
                let top = nextMap.sorted { $0.value > $1.value }.prefix(8)
                nextMap = Dictionary(uniqueKeysWithValues: top.map { ($0.key, $0.value) })
            }
            learnedBigrams[prev] = nextMap
            if learnedBigrams.count > 250 {
                let keys = Array(learnedBigrams.keys.prefix(200))
                learnedBigrams = learnedBigrams.filter { keys.contains($0.key) }
            }
            defaults.set(learnedBigrams, forKey: learnedBigramsKey)
        }
    }

    // MARK: - Android Gboard-Style Auto-Correction & Candidate Strip

    func evaluate(input: String, capitalized: Bool, autoCorrectEnabled: Bool) -> AutoCorrectResult {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return AutoCorrectResult(stripItems: [], primaryIndex: nil, autoCommitWord: nil)
        }

        let lower = trimmed.lowercased()

        // 1. Direct contraction / common typo shortcut (e.g. "im" -> "I'm", "dont" -> "don't", "teh" -> "the")
        if let directFix = Self.autoReplaceMap[lower] {
            let formattedFix = formatCase(directFix, capitalized: capitalized, originalInput: trimmed)
            let extras = prefixMatches(for: lower, excluding: Set([directFix.lowercased(), lower]), limit: 1)
                .map { formatCase($0, capitalized: capitalized, originalInput: trimmed) }

            var items: [String] = []
            items.append("\"\(trimmed)\"")
            items.append(formattedFix)
            if let extra = extras.first {
                items.append(extra)
            }
            return AutoCorrectResult(
                stripItems: items,
                primaryIndex: 1,
                autoCommitWord: autoCorrectEnabled ? formattedFix : nil
            )
        }

        // 2. Gather exact, prefix, and spatial QWERTY typo-tolerant candidates
        let exactExists = containsExact(lower)
        var prefixCandidates: [(String, Double)] = []
        var typoCandidates: [(String, Double)] = []

        for word in allWords {
            let r = Double(rank(for: word))
            if word == lower {
                continue
            }
            if word.hasPrefix(lower) {
                let lenPenalty = Double(word.count - lower.count) * 0.25
                let score = (r / 1500.0) + lenPenalty
                prefixCandidates.append((word, score))
            } else if lower.count >= 2 && abs(word.count - lower.count) <= 2 {
                // Spatial QWERTY weighted Damerau-Levenshtein
                let dist = spatialEditDistance(lower, word, maxCost: lower.count <= 3 ? 1.05 : 1.75)
                if dist <= (lower.count <= 3 ? 1.0 : 1.70) {
                    let freqWeight = r / 2400.0
                    let score = dist + freqWeight
                    typoCandidates.append((word, score))
                }
            }
        }

        prefixCandidates.sort { $0.1 < $1.1 }
        typoCandidates.sort { $0.1 < $1.1 }

        // 3. Decide whether Android-style auto-correction should activate
        if exactExists {
            let exactFormatted = formatCase(lower, capitalized: capitalized, originalInput: trimmed)
            var others: [String] = []
            var seen: Set<String> = [lower]

            for (w, _) in prefixCandidates {
                if seen.insert(w).inserted {
                    others.append(formatCase(w, capitalized: capitalized, originalInput: trimmed))
                    if others.count >= 2 { break }
                }
            }
            if others.count < 2 {
                for (w, _) in typoCandidates {
                    if seen.insert(w).inserted {
                        others.append(formatCase(w, capitalized: capitalized, originalInput: trimmed))
                        if others.count >= 2 { break }
                    }
                }
            }

            // Center slot is the exact word (or capitalized version like "i" -> "I")
            var items: [String] = []
            if let firstOther = others.first {
                items.append(firstOther)
                items.append(exactFormatted)
                if others.count > 1 {
                    items.append(others[1])
                }
                let shouldReplaceCase = (exactFormatted != trimmed)
                return AutoCorrectResult(
                    stripItems: items,
                    primaryIndex: 1,
                    autoCommitWord: (autoCorrectEnabled && shouldReplaceCase) ? exactFormatted : nil
                )
            } else {
                let shouldReplaceCase = (exactFormatted != trimmed)
                return AutoCorrectResult(
                    stripItems: [exactFormatted],
                    primaryIndex: 0,
                    autoCommitWord: (autoCorrectEnabled && shouldReplaceCase) ? exactFormatted : nil
                )
            }
        } else {
            // Typed word is NOT in dictionary -> candidate for auto-correction!
            let bestTypo = typoCandidates.first
            let bestPrefix = prefixCandidates.first

            var primaryRaw: String?
            var confidentAutoCorrect = false

            if let typo = bestTypo, typo.1 < 1.35 {
                primaryRaw = typo.0
                confidentAutoCorrect = true
            } else if let pref = bestPrefix, lower.count >= 3, pref.0.count - lower.count <= 2, rank(for: pref.0) < 400 {
                primaryRaw = pref.0
                confidentAutoCorrect = false
            } else if let typo = bestTypo {
                primaryRaw = typo.0
                confidentAutoCorrect = typo.1 < 1.55
            } else if let pref = bestPrefix {
                primaryRaw = pref.0
                confidentAutoCorrect = false
            }

            guard let chosen = primaryRaw else {
                return AutoCorrectResult(stripItems: ["\"\(trimmed)\""], primaryIndex: nil, autoCommitWord: nil)
            }

            let primaryFormatted = formatCase(chosen, capitalized: capitalized, originalInput: trimmed)
            var seen: Set<String> = [chosen, lower]
            var thirdCandidate: String?

            for (w, _) in (typoCandidates + prefixCandidates) {
                if seen.insert(w).inserted {
                    thirdCandidate = formatCase(w, capitalized: capitalized, originalInput: trimmed)
                    break
                }
            }

            // Android Gboard layout: [ "verbatim" | BOLD AutoCorrect | Alternative ]
            var items = ["\"\(trimmed)\"", primaryFormatted]
            if let third = thirdCandidate {
                items.append(third)
            }

            return AutoCorrectResult(
                stripItems: items,
                primaryIndex: 1,
                autoCommitWord: (autoCorrectEnabled && confidentAutoCorrect) ? primaryFormatted : nil
            )
        }
    }

    // MARK: - Next-Word Prediction (Bigram)

    func nextWordPredictions(after previousWord: String?, capitalized: Bool, limit: Int = 3) -> [String] {
        guard let prevRaw = previousWord?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !prevRaw.isEmpty else {
            return capitalized ? ["I", "The", "Hello"] : ["I", "the", "you"]
        }

        var results: [String] = []
        var seen: Set<String> = []

        // 1. User's learned bigrams first
        if let userMap = learnedBigrams[prevRaw] {
            let sorted = userMap.sorted { $0.value > $1.value }
            for (word, _) in sorted {
                if seen.insert(word).inserted {
                    results.append(formatCase(word, capitalized: capitalized, originalInput: ""))
                    if results.count >= limit { return results }
                }
            }
        }

        // 2. Built-in common English bigrams
        if let builtIn = Self.builtInBigrams[prevRaw] {
            for word in builtIn {
                if seen.insert(word).inserted {
                    results.append(formatCase(word, capitalized: capitalized, originalInput: ""))
                    if results.count >= limit { return results }
                }
            }
        }

        // 3. Fallback common continuations
        for fallback in ["the", "to", "and", "is", "you"] {
            if results.count >= limit { break }
            if fallback != prevRaw, seen.insert(fallback).inserted {
                results.append(formatCase(fallback, capitalized: capitalized, originalInput: ""))
            }
        }

        return results
    }

    private func prefixMatches(for lower: String, excluding: Set<String>, limit: Int) -> [String] {
        var matches: [(String, Int)] = []
        for word in allWords where word.hasPrefix(lower) && !excluding.contains(word) {
            matches.append((word, rank(for: word)))
        }
        matches.sort { $0.1 < $1.1 }
        return Array(matches.prefix(limit).map { $0.0 })
    }

    private func formatCase(_ word: String, capitalized: Bool, originalInput: String) -> String {
        if word == "i" || word.hasPrefix("i'") {
            return word.prefix(1).uppercased() + word.dropFirst()
        }
        if originalInput.count >= 2 && originalInput == originalInput.uppercased() && originalInput.allSatisfy({ $0.isLetter }) {
            return word.uppercased()
        }
        if capitalized || originalInput.first?.isUppercase == true {
            return word.prefix(1).uppercased() + word.dropFirst()
        }
        return word
    }

    // MARK: - Spatial QWERTY Weighted Damerau-Levenshtein Distance

    private static let qwertyCoords: [Character: CGPoint] = {
        let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        let offsets: [CGFloat] = [0.0, 0.35, 0.85]
        var map: [Character: CGPoint] = [:]
        for (r, row) in rows.enumerated() {
            for (c, ch) in row.enumerated() {
                map[ch] = CGPoint(x: CGFloat(c) + offsets[r], y: CGFloat(r))
            }
        }
        return map
    }()

    private func substitutionCost(_ a: Character, _ b: Character) -> Double {
        if a == b { return 0.0 }
        guard let pa = Self.qwertyCoords[a], let pb = Self.qwertyCoords[b] else {
            return 1.0
        }
        let dist = hypot(pa.x - pb.x, pa.y - pb.y)
        if dist <= 1.25 { return 0.45 }   // Immediately adjacent key (e.g., e/r, a/s, o/p)
        if dist <= 1.85 { return 0.72 }   // Diagonal neighbor
        return 1.05
    }

    private func spatialEditDistance(_ a: String, _ b: String, maxCost: Double) -> Double {
        let ac = Array(a)
        let bc = Array(b)
        let n = ac.count
        let m = bc.count
        if n == 0 { return Double(m) }
        if m == 0 { return Double(n) }

        var dp = Array(repeating: Array(repeating: 0.0, count: m + 1), count: n + 1)
        for i in 0...n { dp[i][0] = Double(i) * 0.85 }
        for j in 0...m { dp[0][j] = Double(j) * 0.85 }

        for i in 1...n {
            var rowMin = Double.greatestFiniteMagnitude
            for j in 1...m {
                let sub = dp[i - 1][j - 1] + substitutionCost(ac[i - 1], bc[j - 1])
                let del = dp[i - 1][j] + 0.85
                let ins = dp[i][j - 1] + 0.85
                var best = min(sub, min(del, ins))

                // Adjacent transposition (e.g. "teh" -> "the", "thansk" -> "thanks")
                if i > 1 && j > 1 && ac[i - 1] == bc[j - 2] && ac[i - 2] == bc[j - 1] {
                    best = min(best, dp[i - 2][j - 2] + 0.45)
                }
                dp[i][j] = best
                if best < rowMin { rowMin = best }
            }
            if rowMin > maxCost { return maxCost + 1.0 }
        }
        return dp[n][m]
    }

    // MARK: - Contractions, Common Typos & Bigrams

    private static let autoReplaceMap: [String: String] = [
        "i": "I",
        "im": "I'm",
        "ive": "I've",
        "ill": "I'll",
        "id": "I'd",
        "dont": "don't",
        "doesnt": "doesn't",
        "didnt": "didn't",
        "wont": "won't",
        "wouldnt": "wouldn't",
        "cant": "can't",
        "couldnt": "couldn't",
        "shouldnt": "shouldn't",
        "isnt": "isn't",
        "arent": "aren't",
        "wasnt": "wasn't",
        "werent": "weren't",
        "havent": "haven't",
        "hasnt": "hasn't",
        "hadnt": "hadn't",
        "youre": "you're",
        "youve": "you've",
        "youll": "you'll",
        "theyre": "they're",
        "theyve": "they've",
        "weve": "we've",
        "thats": "that's",
        "whats": "what's",
        "whos": "who's",
        "wheres": "where's",
        "theres": "there's",
        "heres": "here's",
        "lets": "let's",
        "teh": "the",
        "adn": "and",
        "taht": "that",
        "wiht": "with",
        "thier": "their",
        "recieve": "receive",
        "definately": "definitely",
        "seperate": "separate",
        "occured": "occurred",
        "becuase": "because",
        "beacuse": "because",
        "untill": "until",
        "tommorow": "tomorrow",
        "tomorow": "tomorrow",
        "wierd": "weird",
        "freind": "friend",
        "thansk": "thanks",
        "thankx": "thanks",
        "plz": "please",
        "pls": "please",
        "u": "you",
        "ur": "your",
        "r": "are",
        "yoy": "you",
        "helo": "hello",
        "hllo": "hello",
        "gppd": "good",
        "kewboard": "keyboard"
    ]

    private static let builtInBigrams: [String: [String]] = [
        "i": ["am", "have", "think"],
        "i'm": ["not", "so", "going"],
        "i'll": ["be", "see", "let"],
        "you": ["are", "can", "have"],
        "you're": ["welcome", "right", "the"],
        "we": ["are", "can", "have"],
        "they": ["are", "have", "were"],
        "it": ["is", "was", "will"],
        "it's": ["a", "not", "so"],
        "that's": ["great", "a", "why"],
        "what": ["is", "are", "do"],
        "how": ["are", "much", "about"],
        "are": ["you", "we", "they"],
        "do": ["you", "not", "it"],
        "did": ["you", "not", "it"],
        "can": ["you", "i", "we"],
        "could": ["you", "be", "not"],
        "would": ["you", "be", "like"],
        "will": ["be", "you", "have"],
        "thank": ["you", "goodness", "god"],
        "thanks": ["for", "a", "so"],
        "good": ["morning", "night", "luck"],
        "see": ["you", "if", "it"],
        "let": ["me", "us", "you"],
        "let's": ["go", "do", "see"],
        "have": ["a", "to", "you"],
        "want": ["to", "a", "you"],
        "need": ["to", "a", "help"],
        "going": ["to", "on", "out"],
        "looking": ["for", "forward", "at"],
        "don't": ["know", "worry", "think"],
        "no": ["problem", "way", "worries"],
        "of": ["course", "the", "my"],
        "on": ["the", "my", "your"],
        "in": ["the", "a", "my"],
        "to": ["be", "the", "do"],
        "for": ["the", "you", "me"],
        "with": ["you", "the", "me"],
        "at": ["the", "home", "work"],
        "so": ["much", "good", "far"],
        "very": ["much", "good", "nice"],
        "happy": ["birthday", "to", "with"],
        "sorry": ["for", "about", "to"],
        "please": ["let", "send", "check"]
    ]

    private static let builtInWordList: [String] = {
        let raw = """
        the be to of and a in that have i it for not on with he as you do at this but his by from they we say her she or an will my one all would there their what so up out if about who get which go me when make can like time no just him know take people into year your good some could them see other than then now look only come its over think also back after use two how our work first well way even new want because any these give day most us
        is are was were been being am has had did does doing done going went gone got getting made making said says saying told tell telling asked ask asking came coming took taking gave giving found find finding saw seen seeing knew known knowing thought thinking felt feel feeling left leave leaving put putting kept keep keeping let letting began begin beginning seemed seem seeming helped help helping talked talk talking turned turn turning started start starting showed show showing heard hear hearing played play playing ran run running moved move moving lived live living believed believe hold holding brought bring bringing happened happen happening wrote write writing provided provide sat sit sitting stood stand standing lost lose losing paid pay paying met meet meeting included include continued continue set setting learned learn learning changed change changing led lead leading understood understand watched watch watching followed follow following stopped stop stopping created create creating spoke speak speaking read reading allowed allow added add adding spent spend spending grew grow growing opened open opening walked walk walking won win winning offered offer remembered remember loved love loving considered consider appeared appear bought buy buying waited wait waiting served serve died die dying sent send sending expected expect built build building stayed stay staying fell fall falling cut cutting reached reach killed kill remaining remain suggested suggest raised raise passed pass passing sold sell selling required require reported report decided decide pulled pull
        hello hi hey thanks thank please sorry okay ok yes yeah yep nope sure maybe great awesome nice cool fine good morning afternoon evening night welcome bye goodbye see soon later today tomorrow yesterday always never sometimes often usually already still yet again here there everywhere somewhere anywhere nowhere really very much more less little few many lot lots too enough almost quite pretty rather
        i'm i've i'll i'd you're you've you'll you'd he's she's it's we're we've we'll they're they've they'll don't doesn't didn't won't wouldn't can't couldn't shouldn't isn't aren't wasn't weren't haven't hasn't hadn't let's that's what's who's where's there's here's
        man men woman women child children boy girl friend friends family mother mom father dad brother sister parent parents baby husband wife guy guys person everyone someone anyone nobody everybody somebody anybody
        world life hand part place case week month year hour minute second moment thing things point government company number group problem fact home house room door window wall floor bed table chair car bus train plane bike road street city town country state area water food coffee tea lunch dinner breakfast eat eating drink drinking sleep sleeping wake waking
        phone iphone ipad mac macbook apple google android ios app apps keyboard gboard swipe type typing text message chat email mail photo photos video videos music song game games play store download install update version code coding dev developer build test bug fix feature github repo server cloud data file files folder link url website internet wifi network bluetooth battery screen display camera audio sound volume setting settings theme dark light mode border borderless
        love happy sad angry tired busy free ready late early fast slow quick easy hard simple clear true false right wrong real fake open close start stop next previous last best better worse worst big small large tiny long short high low old young hot cold warm cool clean dirty full empty safe loud quiet strong weak light heavy dark bright
        need want wish hope try trying check checking send sending call calling text texting reply replying share sharing save saving copy paste delete remove edit search filter sort pin unpin click tap press hold slide swipe scroll zoom
        money price cost pay buy sell shop store order delivery package bank card cash free cheap expensive
        school class student teacher exam study homework book books read page paper pen note notes project team meeting office job career boss salary
        health doctor hospital medicine sick hurt pain exercise gym run walk swim sleep rest
        weather sun sunny rain rainy snow wind cold hot temperature degree
        color red blue green yellow orange purple pink black white gray brown
        zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty thirty forty fifty sixty seventy eighty ninety hundred thousand million billion
        monday tuesday wednesday thursday friday saturday sunday january february march april may june july august september october november december
        because although however therefore though while since until unless whether before after during between among through across around behind beside inside outside above below under near toward against without within along
        something anything nothing everything himself herself itself themselves myself yourself ourselves
        actually basically probably definitely obviously honestly seriously literally especially completely totally absolutely exactly finally suddenly quickly slowly carefully easily simply directly immediately
        idea plan goal step task list item option choice result reason answer question detail info information example sample guide tutorial tip trick note warning error issue solution
        music movie film show series anime manga comic art design style layout font icon button menu bar panel tab view screen page
        taiwan taipei japan tokyo korea china america english chinese japanese language translate translation dictionary word words sentence paragraph
        amazing wonderful fantastic brilliant perfect excellent superb lovely cute funny hilarious crazy wild weird strange interesting boring exciting awesome sweet chill
        wait hold minute second moment hang sec brb btw imo tbh lol lmao omg wtf idk nvm thx ty np gg wp
        receive separate occurred birthday forward worry worries course luck
        """
        return raw
            .components(separatedBy: .whitespacesAndNewlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
    }()
}
