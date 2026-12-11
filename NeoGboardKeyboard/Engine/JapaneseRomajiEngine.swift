import Foundation

final class JapaneseRomajiEngine {
    static let shared = JapaneseRomajiEngine()

    private init() {}

    /// Converts a lowercase Romaji string into Hiragana + Katakana candidates.
    func convert(_ romaji: String) -> (hiragana: String, katakana: String) {
        let lower = romaji.lowercased()
        let hira = toHiragana(lower)
        let kata = hiraganaToKatakana(hira)
        return (hira, kata)
    }

    private func toHiragana(_ input: String) -> String {
        let chars = Array(input)
        var out = ""
        var i = 0
        let n = chars.count

        while i < n {
            // Double consonant -> っ (except 'n')
            if i + 1 < n && chars[i] == chars[i + 1] && chars[i] != "n" && !"aeiou".contains(chars[i]) {
                out.append("っ")
                i += 1
                continue
            }

            // 3-char match (sha, chi, tsu, kya, etc.)
            if i + 3 <= n {
                let s3 = String(chars[i..<(i + 3)])
                if let mapped = Self.table3[s3] {
                    out.append(mapped)
                    i += 3
                    continue
                }
            }

            // 2-char match (ka, ki, nn, etc.)
            if i + 2 <= n {
                let s2 = String(chars[i..<(i + 2)])
                if let mapped = Self.table2[s2] {
                    out.append(mapped)
                    i += 2
                    continue
                }
            }

            // Single 'n' followed by non-vowel/non-y -> ん
            if chars[i] == "n" && i + 1 < n && !"aeiouy".contains(chars[i + 1]) {
                out.append("ん")
                i += 1
                continue
            }

            // 1-char vowel / punctuation
            let s1 = String(chars[i])
            if let mapped = Self.table1[s1] {
                out.append(mapped)
            } else {
                out.append(chars[i])
            }
            i += 1
        }
        return out
    }

    private func hiraganaToKatakana(_ hira: String) -> String {
        var out = ""
        for scalar in hira.unicodeScalars {
            if scalar.value >= 0x3041 && scalar.value <= 0x3096,
               let kata = UnicodeScalar(scalar.value + 0x60) {
                out.unicodeScalars.append(kata)
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    private static let table1: [String: String] = [
        "a": "あ", "i": "い", "u": "う", "e": "え", "o": "お", "-": "ー"
    ]

    private static let table2: [String: String] = [
        "ka": "か", "ki": "き", "ku": "く", "ke": "け", "ko": "こ",
        "ga": "が", "gi": "ぎ", "gu": "ぐ", "ge": "げ", "go": "ご",
        "sa": "さ", "si": "し", "su": "す", "se": "せ", "so": "そ",
        "za": "ざ", "zi": "じ", "zu": "ず", "ze": "ぜ", "zo": "ぞ",
        "ja": "じゃ", "ji": "じ", "ju": "じゅ", "je": "じぇ", "jo": "じょ",
        "ta": "た", "ti": "ち", "tu": "つ", "te": "て", "to": "と",
        "da": "だ", "di": "ぢ", "du": "づ", "de": "で", "do": "ど",
        "na": "な", "ni": "に", "nu": "ぬ", "ne": "ね", "no": "の",
        "nn": "ん", "n'": "ん",
        "ha": "は", "hi": "ひ", "hu": "ふ", "fu": "ふ", "he": "へ", "ho": "ほ",
        "ba": "ば", "bi": "び", "bu": "ぶ", "be": "べ", "bo": "ぼ",
        "pa": "ぱ", "pi": "ぴ", "pu": "ぷ", "pe": "ぺ", "po": "ぽ",
        "ma": "ま", "mi": "み", "mu": "む", "me": "め", "mo": "も",
        "ya": "や", "yu": "ゆ", "yo": "よ",
        "ra": "ら", "ri": "り", "ru": "る", "re": "れ", "ro": "ろ",
        "la": "ら", "li": "り", "lu": "る", "le": "れ", "lo": "ろ",
        "wa": "わ", "wo": "を"
    ]

    private static let table3: [String: String] = [
        "shi": "し", "chi": "ち", "tsu": "つ",
        "kya": "きゃ", "kyu": "きゅ", "kyo": "きょ",
        "gya": "ぎゃ", "gyu": "ぎゅ", "gyo": "ぎょ",
        "sha": "しゃ", "shu": "しゅ", "sho": "しょ",
        "sya": "しゃ", "syu": "しゅ", "syo": "しょ",
        "cha": "ちゃ", "chu": "ちゅ", "cho": "ちょ",
        "tya": "ちゃ", "tyu": "ちゅ", "tyo": "ちょ",
        "nya": "にゃ", "nyu": "にゅ", "nyo": "にょ",
        "hya": "ひゃ", "hyu": "ひゅ", "hyo": "ひょ",
        "bya": "びゃ", "byu": "びゅ", "byo": "びょ",
        "pya": "ぴゃ", "pyu": "ぴゅ", "pyo": "ぴょ",
        "mya": "みゃ", "myu": "みゅ", "myo": "みょ",
        "rya": "りゃ", "ryu": "りゅ", "ryo": "りょ",
        "jya": "じゃ", "jyu": "じゅ", "jyo": "じょ"
    ]
}
