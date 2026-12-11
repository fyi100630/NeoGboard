import UIKit

enum KeyboardPage: Equatable {
    case zhuyin
    case letters
    case numbers
    case symbols
}

enum ShiftState: Equatable {
    case off
    case shifted
    case capsLock
}

enum KeyAction: Equatable {
    case character(String)
    case zhuyin(Character)
    case shift
    case backspace
    case switchPage(KeyboardPage)
    case switchLanguage
    case globe
    case space
    case enter
    case emoji
}

enum KeyVisualStyle {
    case regular
    case special
    case accent
    case space
}

struct KeySpec {
    let id: String
    let label: String
    let secondaryHint: String?
    let systemImage: String?
    let action: KeyAction
    let style: KeyVisualStyle
    let widthWeight: CGFloat
    let alternatives: [String]

    init(
        label: String,
        secondaryHint: String? = nil,
        systemImage: String? = nil,
        action: KeyAction,
        style: KeyVisualStyle = .regular,
        widthWeight: CGFloat = 1.0,
        alternatives: [String] = []
    ) {
        self.id = "\(label)_\(action)"
        self.label = label
        self.secondaryHint = secondaryHint
        self.systemImage = systemImage
        self.action = action
        self.style = style
        self.widthWeight = widthWeight
        self.alternatives = alternatives
    }
}

enum KeyboardLayouts {
    static let numberRow: [KeySpec] = [
        KeySpec(label: "1", action: .character("1"), alternatives: ["¹", "½", "⅓"]),
        KeySpec(label: "2", action: .character("2"), alternatives: ["²", "⅔"]),
        KeySpec(label: "3", action: .character("3"), alternatives: ["³", "¾"]),
        KeySpec(label: "4", action: .character("4")),
        KeySpec(label: "5", action: .character("5")),
        KeySpec(label: "6", action: .character("6")),
        KeySpec(label: "7", action: .character("7")),
        KeySpec(label: "8", action: .character("8")),
        KeySpec(label: "9", action: .character("9")),
        KeySpec(label: "0", action: .character("0"), alternatives: ["°", "∅"])
    ]

    static func rows(
        page: KeyboardPage,
        language: InputLanguage,
        nextLanguageBadge: String,
        shiftState: ShiftState,
        showNumberRow: Bool,
        needsGlobeKey: Bool,
        returnTitle: String
    ) -> [[KeySpec]] {
        var result: [[KeySpec]] = []

        switch page {
        case .zhuyin:
            // Android Gboard Standard Taiwanese 41-Key Zhuyin Layout (大千佈局)
            let zr1: [(Character, String?)] = [
                ("ㄅ", "1"), ("ㄉ", "2"), ("ˇ", "3"), ("ˋ", "4"), ("ㄓ", "5"),
                ("ˊ", "6"), ("˙", "7"), ("ㄚ", "8"), ("ㄞ", "9"), ("ㄢ", "0"), ("ㄦ", "-")
            ]
            let zr2: [Character] = ["ㄆ", "ㄊ", "ㄍ", "ㄐ", "ㄔ", "ㄗ", "ㄧ", "ㄛ", "ㄟ", "ㄣ"]
            let zr3: [Character] = ["ㄇ", "ㄋ", "ㄎ", "ㄑ", "ㄕ", "ㄘ", "ㄨ", "ㄜ", "ㄠ", "ㄤ"]
            let zr4: [Character] = ["ㄈ", "ㄌ", "ㄏ", "ㄒ", "ㄖ", "ㄙ", "ㄩ", "ㄝ", "ㄡ", "ㄥ"]

            result.append(zr1.map { ch, hint in
                let isTone = ZhuyinEngine.tonesSet.contains(ch)
                let alts: [String] = hint.map { [$0] } ?? []
                return KeySpec(
                    label: String(ch),
                    secondaryHint: hint,
                    action: .zhuyin(ch),
                    style: isTone ? .special : .regular,
                    widthWeight: 1.0,
                    alternatives: alts
                )
            })
            result.append(zr2.map { ch in
                KeySpec(label: String(ch), action: .zhuyin(ch), style: .regular, widthWeight: 1.0)
            })
            result.append(zr3.map { ch in
                KeySpec(label: String(ch), action: .zhuyin(ch), style: .regular, widthWeight: 1.0)
            })
            var row4Keys = zr4.map { ch in
                KeySpec(label: String(ch), action: .zhuyin(ch), style: .regular, widthWeight: 1.0)
            }
            row4Keys.append(KeySpec(label: "", systemImage: "delete.left", action: .backspace, style: .special, widthWeight: 1.25))
            result.append(row4Keys)

            result.append(bottomRow(currentPage: .zhuyin, language: language, nextLanguageBadge: nextLanguageBadge, needsGlobeKey: needsGlobeKey, returnTitle: returnTitle))

        case .letters:
            if showNumberRow {
                result.append(numberRow)
            }
            let upper = (shiftState != .off)
            let r1: [(String, String?, [String])] = [
                ("q", "1", ["1", "q"]),
                ("w", "2", ["2", "w"]),
                ("e", "3", ["3", "é", "è", "ê", "ë"]),
                ("r", "4", ["4", "r"]),
                ("t", "5", ["5", "t"]),
                ("y", "6", ["6", "ÿ"]),
                ("u", "7", ["7", "ú", "ù", "û", "ü"]),
                ("i", "8", ["8", "í", "ì", "î", "ï"]),
                ("o", "9", ["9", "ó", "ò", "ô", "ö", "ø"]),
                ("p", "0", ["0", "p"])
            ]
            let r2: [(String, String?, [String])] = [
                ("a", "@", ["@", "á", "à", "â", "ä", "æ"]),
                ("s", "#", ["#", "ß", "ś", "š"]),
                ("d", "$", ["$", "d"]),
                ("f", "_", ["_", "f"]),
                ("g", "&", ["&", "g"]),
                ("h", "-", ["-", "h"]),
                ("j", "+", ["+", "j"]),
                ("k", "(", ["(", "k"]),
                ("l", ")", [")", "l"])
            ]
            let r3: [(String, String?, [String])] = [
                ("z", "*", ["*", "ž", "ź"]),
                ("x", "\"", ["\"", "x"]),
                ("c", "'", ["'", "ç", "ć", "č"]),
                ("v", ":", [":", "v"]),
                ("b", ";", [";", "b"]),
                ("n", "!", ["!", "ñ", "ń"]),
                ("m", "?", ["?", "m"])
            ]

            result.append(r1.map { char, hint, alts in
                let display = upper ? char.uppercased() : char
                let altList = upper ? alts.map { $0.uppercased() } : alts
                return KeySpec(label: display, secondaryHint: showNumberRow ? nil : hint, action: .character(display), alternatives: altList)
            })

            result.append(r2.map { char, hint, alts in
                let display = upper ? char.uppercased() : char
                let altList = upper ? alts.map { $0.uppercased() } : alts
                return KeySpec(label: display, secondaryHint: hint, action: .character(display), alternatives: altList)
            })

            let shiftIcon: String
            switch shiftState {
            case .off: shiftIcon = "shift"
            case .shifted: shiftIcon = "shift.fill"
            case .capsLock: shiftIcon = "capslock.fill"
            }

            var row3Keys: [KeySpec] = [
                KeySpec(label: "", systemImage: shiftIcon, action: .shift, style: shiftState == .off ? .special : .accent, widthWeight: 1.45)
            ]
            row3Keys.append(contentsOf: r3.map { char, hint, alts in
                let display = upper ? char.uppercased() : char
                let altList = upper ? alts.map { $0.uppercased() } : alts
                return KeySpec(label: display, secondaryHint: hint, action: .character(display), alternatives: altList)
            })
            row3Keys.append(
                KeySpec(label: "", systemImage: "delete.left", action: .backspace, style: .special, widthWeight: 1.45)
            )
            result.append(row3Keys)

            result.append(bottomRow(currentPage: .letters, language: language, nextLanguageBadge: nextLanguageBadge, needsGlobeKey: needsGlobeKey, returnTitle: returnTitle))

        case .numbers:
            let r1 = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
            let r2 = language == .zhuyin
                ? ["，", "。", "、", "：", "；", "（", "）", "「", "」", "～"]
                : ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""]
            let r3 = language == .zhuyin
                ? ["？", "！", "…", "—", "『", "』"]
                : [".", ",", "?", "!", "'"]
            result.append(r1.map { KeySpec(label: $0, action: .character($0)) })
            result.append(r2.map { KeySpec(label: $0, action: .character($0)) })
            var row3: [KeySpec] = [
                KeySpec(label: "#+=", action: .switchPage(.symbols), style: .special, widthWeight: 1.45)
            ]
            row3.append(contentsOf: r3.map { KeySpec(label: $0, action: .character($0), widthWeight: language == .zhuyin ? 1.18 : 1.4) })
            row3.append(KeySpec(label: "", systemImage: "delete.left", action: .backspace, style: .special, widthWeight: 1.45))
            result.append(row3)
            result.append(bottomRow(currentPage: .numbers, language: language, nextLanguageBadge: nextLanguageBadge, needsGlobeKey: needsGlobeKey, returnTitle: returnTitle))

        case .symbols:
            let r1 = ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="]
            let r2 = ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"]
            let r3 = ["-", "/", "@", "\"", "'"]
            result.append(r1.map { KeySpec(label: $0, action: .character($0)) })
            result.append(r2.map { KeySpec(label: $0, action: .character($0)) })
            var row3: [KeySpec] = [
                KeySpec(label: "123", action: .switchPage(.numbers), style: .special, widthWeight: 1.45)
            ]
            row3.append(contentsOf: r3.map { KeySpec(label: $0, action: .character($0), widthWeight: 1.4) })
            row3.append(KeySpec(label: "", systemImage: "delete.left", action: .backspace, style: .special, widthWeight: 1.45))
            result.append(row3)
            result.append(bottomRow(currentPage: .symbols, language: language, nextLanguageBadge: nextLanguageBadge, needsGlobeKey: needsGlobeKey, returnTitle: returnTitle))
        }

        return result
    }

    private static func bottomRow(
        currentPage: KeyboardPage,
        language: InputLanguage,
        nextLanguageBadge: String,
        needsGlobeKey: Bool,
        returnTitle: String
    ) -> [KeySpec] {
        var row: [KeySpec] = []
        let primaryPage: KeyboardPage = (language == .zhuyin) ? .zhuyin : .letters

        if currentPage == .zhuyin || currentPage == .letters {
            row.append(KeySpec(label: "?123", action: .switchPage(.numbers), style: .special, widthWeight: 1.35))
        } else {
            row.append(KeySpec(label: language == .zhuyin ? "注音" : (language == .japanese ? "あいう" : "ABC"), action: .switchPage(primaryPage), style: .special, widthWeight: 1.35))
        }

        if needsGlobeKey {
            row.append(KeySpec(label: "", systemImage: "globe", action: .globe, style: .special, widthWeight: 0.95))
        } else {
            row.append(KeySpec(label: "", systemImage: "face.smiling", action: .emoji, style: .special, widthWeight: 0.95))
        }

        // Dedicated language switch key (cycles through all enabled languages!)
        row.append(KeySpec(
            label: nextLanguageBadge,
            action: .switchLanguage,
            style: .special,
            widthWeight: 0.95
        ))

        if language == .zhuyin {
            row.append(KeySpec(label: "，", action: .character("，"), style: .regular, widthWeight: 0.85, alternatives: ["、", "；", "：", "（", "）"]))
            row.append(KeySpec(label: "一聲 / 空白", action: .space, style: .space, widthWeight: 3.35))
            row.append(KeySpec(label: "。", action: .character("。"), style: .regular, widthWeight: 0.85, alternatives: ["？", "！", "，", "…", "～", "「", "」"]))
        } else if language == .japanese {
            row.append(KeySpec(label: "、", action: .character("、"), style: .regular, widthWeight: 0.85, alternatives: ["，", "・", "「", "」"]))
            row.append(KeySpec(label: "日本語", action: .space, style: .space, widthWeight: 3.35))
            row.append(KeySpec(label: "。", action: .character("。"), style: .regular, widthWeight: 0.85, alternatives: ["？", "！", "ー", "…", "～"]))
        } else {
            row.append(KeySpec(label: ",", action: .character(","), style: .regular, widthWeight: 0.85, alternatives: ["，", ";", ":"]))
            row.append(KeySpec(label: "English", action: .space, style: .space, widthWeight: 3.35))
            row.append(KeySpec(label: ".", action: .character("."), style: .regular, widthWeight: 0.85, alternatives: ["。", "?", "!", ",", "/", "@", "#"]))
        }

        row.append(KeySpec(label: returnTitle, systemImage: returnTitle.isEmpty ? "return" : nil, action: .enter, style: .accent, widthWeight: 1.55))
        return row
    }
}
