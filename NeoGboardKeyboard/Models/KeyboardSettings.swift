import Foundation
import UIKit

enum InputLanguage: String, CaseIterable, Codable {
    case zhuyin
    case english

    var displayName: String {
        switch self {
        case .zhuyin: return "注音"
        case .english: return "English"
        }
    }
}

enum KeyboardThemeID: String, CaseIterable, Codable {
    case auto
    case light
    case dark
    case amoled
    case ocean
    case sunset
    case forest
    case sakura
    case cyber
    case customPhoto

    var displayName: String {
        switch self {
        case .auto: return "自動"
        case .light: return "淺色"
        case .dark: return "深色"
        case .amoled: return "純黑"
        case .ocean: return "海洋藍"
        case .sunset: return "日落橘"
        case .forest: return "森林綠"
        case .sakura: return "櫻花粉"
        case .cyber: return "賽博紫"
        case .customPhoto: return "自訂底圖"
        }
    }
}

enum OneHandedMode: String, CaseIterable, Codable {
    case off
    case left
    case right

    var displayName: String {
        switch self {
        case .off: return "關閉"
        case .left: return "左手"
        case .right: return "右手"
        }
    }
}

enum KeyboardHeightPreset: String, CaseIterable, Codable {
    case compact
    case normal
    case tall
    case extraTall

    var displayName: String {
        switch self {
        case .compact: return "矮"
        case .normal: return "標準"
        case .tall: return "高"
        case .extraTall: return "超高"
        }
    }

    var rowHeight: CGFloat {
        switch self {
        case .compact: return 46
        case .normal: return 53
        case .tall: return 59
        case .extraTall: return 65
        }
    }
}

struct KeyboardSettingsData: Codable {
    var inputLanguage: InputLanguage = .zhuyin
    var theme: KeyboardThemeID = .auto
    var accentColorIndex: Int = 0
    var showKeyBorders: Bool = true
    var fullBleedMode: Bool = true
    var heightPreset: KeyboardHeightPreset = .normal
    var keyOpacity: Double = 0.85
    var backgroundDim: Double = 0.42

    var showNumberRow: Bool = true
    var autoCorrectEnabled: Bool = true
    var nextWordPrediction: Bool = true
    var doubleSpacePeriod: Bool = true
    var glideTypingEnabled: Bool = true
    var autoCapitalize: Bool = true
    var spacebarCursorControl: Bool = true
    var hapticFeedback: Bool = true
    var keyPopupPreview: Bool = true
    var oneHandedMode: OneHandedMode = .off
}

final class KeyboardSettings {
    static let shared = KeyboardSettings()
    static let didChangeNotification = Notification.Name("NeoGboardSettingsDidChange")

    private let storageKey = "neogboard.keyboard.settings.v2"
    private let defaults = UserDefaults.standard

    var data: KeyboardSettingsData {
        didSet {
            save()
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }

    private init() {
        if let raw = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(KeyboardSettingsData.self, from: raw) {
            self.data = decoded
        } else {
            self.data = KeyboardSettingsData()
        }
    }

    private func save() {
        if let encoded = try? JSONEncoder().encode(data) {
            defaults.set(encoded, forKey: storageKey)
        }
    }

    func exportJSON() -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let raw = try? encoder.encode(data) else { return nil }
        return String(data: raw, encoding: .utf8)
    }

    @discardableResult
    func importJSON(_ json: String) -> Bool {
        guard let raw = json.trimmingCharacters(in: .whitespacesAndNewlines).data(using: .utf8),
              let decoded = try? JSONDecoder().decode(KeyboardSettingsData.self, from: raw) else {
            return false
        }
        self.data = decoded
        return true
    }

    // MARK: - Custom Background Photo (Stored inside Extension Documents, zero App Groups needed)

    private var customBackgroundURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("custom_keyboard_bg.jpg")
    }

    var hasCustomBackgroundImage: Bool {
        FileManager.default.fileExists(atPath: customBackgroundURL.path)
    }

    func loadCustomBackgroundImage() -> UIImage? {
        guard let data = try? Data(contentsOf: customBackgroundURL) else { return nil }
        return UIImage(data: data)
    }

    @discardableResult
    func saveCustomBackgroundImage(_ image: UIImage) -> Bool {
        // Downscale to <= 900px width to keep Keyboard Extension RAM ultra-low (< 2 MB)
        let maxWidth: CGFloat = 900
        let scale = min(1.0, maxWidth / max(image.size.width, 1))
        let targetSize = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }

        guard let jpeg = resized.jpegData(compressionQuality: 0.78) else { return false }
        do {
            try jpeg.write(to: customBackgroundURL, options: .atomic)
            var updated = data
            updated.theme = .customPhoto
            data = updated
            return true
        } catch {
            return false
        }
    }

    func clearCustomBackgroundImage() {
        try? FileManager.default.removeItem(at: customBackgroundURL)
        if data.theme == .customPhoto {
            var updated = data
            updated.theme = .auto
            data = updated
        }
    }
}
