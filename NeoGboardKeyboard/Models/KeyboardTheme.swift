import UIKit

struct AccentPreset {
    let name: String
    let color: UIColor
    let textColor: UIColor
}

struct KeyboardTheme {
    let background: UIColor
    let gradientColors: [UIColor]?
    let toolbarBackground: UIColor
    let keyBackground: UIColor
    let keyHighlighted: UIColor
    let specialKeyBackground: UIColor
    let specialKeyHighlighted: UIColor
    let accentBackground: UIColor
    let accentHighlighted: UIColor
    let keyText: UIColor
    let secondaryText: UIColor
    let accentText: UIColor
    let keyShadow: UIColor
    let popupBackground: UIColor
    let popupBorder: UIColor
    let swipeTrail: UIColor
    let divider: UIColor
    let showKeyBorders: Bool
    let keyOpacity: CGFloat
    let usesPhotoBackground: Bool
    let backgroundDim: CGFloat

    static let accentPresets: [AccentPreset] = [
        AccentPreset(name: "預設藍", color: UIColor(red: 0.102, green: 0.451, blue: 0.910, alpha: 1.0), textColor: .white),
        AccentPreset(name: "天青", color: UIColor(red: 0.055, green: 0.647, blue: 0.914, alpha: 1.0), textColor: .white),
        AccentPreset(name: "翡翠綠", color: UIColor(red: 0.133, green: 0.694, blue: 0.459, alpha: 1.0), textColor: .white),
        AccentPreset(name: "珊瑚橘", color: UIColor(red: 0.949, green: 0.427, blue: 0.239, alpha: 1.0), textColor: .white),
        AccentPreset(name: "櫻花粉", color: UIColor(red: 0.925, green: 0.349, blue: 0.569, alpha: 1.0), textColor: .white),
        AccentPreset(name: "電光紫", color: UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0), textColor: .white),
        AccentPreset(name: "琥珀金", color: UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1.0), textColor: .black)
    ]

    static func resolve(settings: KeyboardSettingsData, interfaceStyle: UIUserInterfaceStyle) -> KeyboardTheme {
        let base: KeyboardTheme
        switch settings.theme {
        case .auto:
            base = interfaceStyle == .dark ? .darkBase : .lightBase
        case .light:
            base = .lightBase
        case .dark:
            base = .darkBase
        case .amoled:
            base = .amoledBase
        case .ocean:
            base = .oceanBase
        case .sunset:
            base = .sunsetBase
        case .forest:
            base = .forestBase
        case .sakura:
            base = .sakuraBase
        case .cyber:
            base = .cyberBase
        case .customPhoto:
            base = .customPhotoBase
        }

        let accentIdx = max(0, min(settings.accentColorIndex, accentPresets.count - 1))
        let accent = settings.accentColorIndex == 0 ? nil : accentPresets[accentIdx]
        let finalAccent = accent?.color ?? base.accentBackground
        let finalAccentText = accent?.textColor ?? base.accentText

        let opacity = CGFloat(max(0.15, min(1.0, settings.keyOpacity)))
        let dim = CGFloat(max(0.0, min(0.85, settings.backgroundDim)))
        let usePhoto = (settings.theme == .customPhoto) && KeyboardSettings.shared.hasCustomBackgroundImage

        return KeyboardTheme(
            background: usePhoto ? .clear : base.background,
            gradientColors: usePhoto ? nil : base.gradientColors,
            toolbarBackground: usePhoto ? UIColor.black.withAlphaComponent(0.24) : base.toolbarBackground,
            keyBackground: base.keyBackground,
            keyHighlighted: base.keyHighlighted,
            specialKeyBackground: base.specialKeyBackground,
            specialKeyHighlighted: base.specialKeyHighlighted,
            accentBackground: finalAccent,
            accentHighlighted: finalAccent.withAlphaComponent(0.78),
            keyText: base.keyText,
            secondaryText: base.secondaryText,
            accentText: finalAccentText,
            keyShadow: settings.showKeyBorders ? base.keyShadow : .clear,
            popupBackground: base.popupBackground,
            popupBorder: base.popupBorder,
            swipeTrail: finalAccent.withAlphaComponent(0.86),
            divider: base.divider,
            showKeyBorders: settings.showKeyBorders,
            keyOpacity: usePhoto ? opacity : (base.gradientColors != nil ? min(opacity, 0.92) : 1.0),
            usesPhotoBackground: usePhoto,
            backgroundDim: dim
        )
    }

    static let lightBase = KeyboardTheme(
        background: UIColor(red: 0.925, green: 0.937, blue: 0.957, alpha: 1.0),
        gradientColors: nil,
        toolbarBackground: UIColor(red: 0.898, green: 0.914, blue: 0.941, alpha: 1.0),
        keyBackground: .white,
        keyHighlighted: UIColor(red: 0.855, green: 0.882, blue: 0.925, alpha: 1.0),
        specialKeyBackground: UIColor(red: 0.824, green: 0.851, blue: 0.898, alpha: 1.0),
        specialKeyHighlighted: UIColor(red: 0.745, green: 0.784, blue: 0.850, alpha: 1.0),
        accentBackground: UIColor(red: 0.102, green: 0.451, blue: 0.910, alpha: 1.0),
        accentHighlighted: UIColor(red: 0.082, green: 0.365, blue: 0.780, alpha: 1.0),
        keyText: UIColor(red: 0.118, green: 0.125, blue: 0.145, alpha: 1.0),
        secondaryText: UIColor(red: 0.39, green: 0.43, blue: 0.50, alpha: 1.0),
        accentText: .white,
        keyShadow: UIColor(white: 0.0, alpha: 0.16),
        popupBackground: .white,
        popupBorder: UIColor(white: 0.0, alpha: 0.10),
        swipeTrail: UIColor(red: 0.102, green: 0.451, blue: 0.910, alpha: 0.85),
        divider: UIColor(white: 0.0, alpha: 0.08),
        showKeyBorders: true,
        keyOpacity: 1.0,
        usesPhotoBackground: false,
        backgroundDim: 0.0
    )

    static let darkBase = KeyboardTheme(
        background: UIColor(red: 0.114, green: 0.122, blue: 0.137, alpha: 1.0),
        gradientColors: nil,
        toolbarBackground: UIColor(red: 0.094, green: 0.102, blue: 0.118, alpha: 1.0),
        keyBackground: UIColor(red: 0.212, green: 0.224, blue: 0.247, alpha: 1.0),
        keyHighlighted: UIColor(red: 0.310, green: 0.329, blue: 0.365, alpha: 1.0),
        specialKeyBackground: UIColor(red: 0.165, green: 0.176, blue: 0.196, alpha: 1.0),
        specialKeyHighlighted: UIColor(red: 0.255, green: 0.271, blue: 0.302, alpha: 1.0),
        accentBackground: UIColor(red: 0.541, green: 0.706, blue: 0.973, alpha: 1.0),
        accentHighlighted: UIColor(red: 0.420, green: 0.616, blue: 0.945, alpha: 1.0),
        keyText: UIColor(red: 0.933, green: 0.941, blue: 0.957, alpha: 1.0),
        secondaryText: UIColor(red: 0.61, green: 0.64, blue: 0.70, alpha: 1.0),
        accentText: UIColor(red: 0.05, green: 0.13, blue: 0.26, alpha: 1.0),
        keyShadow: UIColor(white: 0.0, alpha: 0.42),
        popupBackground: UIColor(red: 0.263, green: 0.278, blue: 0.310, alpha: 1.0),
        popupBorder: UIColor(white: 1.0, alpha: 0.12),
        swipeTrail: UIColor(red: 0.541, green: 0.706, blue: 0.973, alpha: 0.85),
        divider: UIColor(white: 1.0, alpha: 0.08),
        showKeyBorders: true,
        keyOpacity: 1.0,
        usesPhotoBackground: false,
        backgroundDim: 0.0
    )

    static let amoledBase = KeyboardTheme(
        background: .black,
        gradientColors: nil,
        toolbarBackground: UIColor(white: 0.03, alpha: 1.0),
        keyBackground: UIColor(white: 0.12, alpha: 1.0),
        keyHighlighted: UIColor(white: 0.24, alpha: 1.0),
        specialKeyBackground: UIColor(white: 0.08, alpha: 1.0),
        specialKeyHighlighted: UIColor(white: 0.18, alpha: 1.0),
        accentBackground: UIColor(red: 0.259, green: 0.522, blue: 0.957, alpha: 1.0),
        accentHighlighted: UIColor(red: 0.180, green: 0.420, blue: 0.860, alpha: 1.0),
        keyText: .white,
        secondaryText: UIColor(white: 0.58, alpha: 1.0),
        accentText: .white,
        keyShadow: .clear,
        popupBackground: UIColor(white: 0.20, alpha: 1.0),
        popupBorder: UIColor(white: 1.0, alpha: 0.16),
        swipeTrail: UIColor(red: 0.259, green: 0.522, blue: 0.957, alpha: 0.90),
        divider: UIColor(white: 1.0, alpha: 0.10),
        showKeyBorders: true,
        keyOpacity: 1.0,
        usesPhotoBackground: false,
        backgroundDim: 0.0
    )

    static let oceanBase = KeyboardTheme(
        background: UIColor(red: 0.055, green: 0.105, blue: 0.175, alpha: 1.0),
        gradientColors: [
            UIColor(red: 0.055, green: 0.118, blue: 0.215, alpha: 1.0),
            UIColor(red: 0.031, green: 0.188, blue: 0.286, alpha: 1.0)
        ],
        toolbarBackground: UIColor.black.withAlphaComponent(0.18),
        keyBackground: UIColor(red: 0.125, green: 0.215, blue: 0.325, alpha: 0.88),
        keyHighlighted: UIColor(red: 0.20, green: 0.33, blue: 0.48, alpha: 0.95),
        specialKeyBackground: UIColor(red: 0.085, green: 0.155, blue: 0.245, alpha: 0.85),
        specialKeyHighlighted: UIColor(red: 0.15, green: 0.25, blue: 0.38, alpha: 0.95),
        accentBackground: UIColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 1.0),
        accentHighlighted: UIColor(red: 0.114, green: 0.620, blue: 0.875, alpha: 1.0),
        keyText: UIColor(red: 0.93, green: 0.97, blue: 1.0, alpha: 1.0),
        secondaryText: UIColor(red: 0.58, green: 0.75, blue: 0.90, alpha: 1.0),
        accentText: UIColor(red: 0.04, green: 0.11, blue: 0.18, alpha: 1.0),
        keyShadow: UIColor(white: 0.0, alpha: 0.32),
        popupBackground: UIColor(red: 0.15, green: 0.27, blue: 0.40, alpha: 1.0),
        popupBorder: UIColor(red: 0.40, green: 0.75, blue: 1.0, alpha: 0.25),
        swipeTrail: UIColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 0.90),
        divider: UIColor(white: 1.0, alpha: 0.10),
        showKeyBorders: true,
        keyOpacity: 0.88,
        usesPhotoBackground: false,
        backgroundDim: 0.0
    )

    static let sunsetBase = KeyboardTheme(
        background: UIColor(red: 0.18, green: 0.09, blue: 0.15, alpha: 1.0),
        gradientColors: [
            UIColor(red: 0.24, green: 0.09, blue: 0.18, alpha: 1.0),
            UIColor(red: 0.44, green: 0.16, blue: 0.16, alpha: 1.0)
        ],
        toolbarBackground: UIColor.black.withAlphaComponent(0.20),
        keyBackground: UIColor(white: 1.0, alpha: 0.14),
        keyHighlighted: UIColor(white: 1.0, alpha: 0.28),
        specialKeyBackground: UIColor(white: 0.0, alpha: 0.26),
        specialKeyHighlighted: UIColor(white: 1.0, alpha: 0.20),
        accentBackground: UIColor(red: 0.984, green: 0.573, blue: 0.235, alpha: 1.0),
        accentHighlighted: UIColor(red: 0.88, green: 0.45, blue: 0.16, alpha: 1.0),
        keyText: UIColor(red: 1.0, green: 0.96, blue: 0.93, alpha: 1.0),
        secondaryText: UIColor(red: 0.98, green: 0.78, blue: 0.70, alpha: 1.0),
        accentText: UIColor(red: 0.16, green: 0.05, blue: 0.03, alpha: 1.0),
        keyShadow: UIColor(white: 0.0, alpha: 0.28),
        popupBackground: UIColor(red: 0.34, green: 0.14, blue: 0.18, alpha: 1.0),
        popupBorder: UIColor(white: 1.0, alpha: 0.18),
        swipeTrail: UIColor(red: 0.984, green: 0.573, blue: 0.235, alpha: 0.90),
        divider: UIColor(white: 1.0, alpha: 0.12),
        showKeyBorders: true,
        keyOpacity: 0.85,
        usesPhotoBackground: false,
        backgroundDim: 0.0
    )

    static let forestBase = KeyboardTheme(
        background: UIColor(red: 0.07, green: 0.14, blue: 0.11, alpha: 1.0),
        gradientColors: [
            UIColor(red: 0.06, green: 0.14, blue: 0.11, alpha: 1.0),
            UIColor(red: 0.09, green: 0.22, blue: 0.16, alpha: 1.0)
        ],
        toolbarBackground: UIColor.black.withAlphaComponent(0.18),
        keyBackground: UIColor(white: 1.0, alpha: 0.13),
        keyHighlighted: UIColor(white: 1.0, alpha: 0.26),
        specialKeyBackground: UIColor(white: 0.0, alpha: 0.25),
        specialKeyHighlighted: UIColor(white: 1.0, alpha: 0.20),
        accentBackground: UIColor(red: 0.204, green: 0.827, blue: 0.600, alpha: 1.0),
        accentHighlighted: UIColor(red: 0.13, green: 0.68, blue: 0.48, alpha: 1.0),
        keyText: UIColor(red: 0.92, green: 0.99, blue: 0.95, alpha: 1.0),
        secondaryText: UIColor(red: 0.62, green: 0.84, blue: 0.74, alpha: 1.0),
        accentText: UIColor(red: 0.03, green: 0.14, blue: 0.09, alpha: 1.0),
        keyShadow: UIColor(white: 0.0, alpha: 0.30),
        popupBackground: UIColor(red: 0.11, green: 0.25, blue: 0.19, alpha: 1.0),
        popupBorder: UIColor(white: 1.0, alpha: 0.16),
        swipeTrail: UIColor(red: 0.204, green: 0.827, blue: 0.600, alpha: 0.90),
        divider: UIColor(white: 1.0, alpha: 0.10),
        showKeyBorders: true,
        keyOpacity: 0.85,
        usesPhotoBackground: false,
        backgroundDim: 0.0
    )

    static let sakuraBase = KeyboardTheme(
        background: UIColor(red: 0.985, green: 0.935, blue: 0.955, alpha: 1.0),
        gradientColors: [
            UIColor(red: 0.992, green: 0.945, blue: 0.965, alpha: 1.0),
            UIColor(red: 0.965, green: 0.885, blue: 0.925, alpha: 1.0)
        ],
        toolbarBackground: UIColor(red: 0.965, green: 0.895, blue: 0.928, alpha: 0.88),
        keyBackground: UIColor(white: 1.0, alpha: 0.90),
        keyHighlighted: UIColor(red: 0.96, green: 0.82, blue: 0.88, alpha: 1.0),
        specialKeyBackground: UIColor(red: 0.93, green: 0.82, blue: 0.87, alpha: 0.90),
        specialKeyHighlighted: UIColor(red: 0.88, green: 0.74, blue: 0.81, alpha: 1.0),
        accentBackground: UIColor(red: 0.910, green: 0.310, blue: 0.545, alpha: 1.0),
        accentHighlighted: UIColor(red: 0.80, green: 0.23, blue: 0.45, alpha: 1.0),
        keyText: UIColor(red: 0.24, green: 0.10, blue: 0.16, alpha: 1.0),
        secondaryText: UIColor(red: 0.56, green: 0.34, blue: 0.43, alpha: 1.0),
        accentText: .white,
        keyShadow: UIColor(red: 0.60, green: 0.25, blue: 0.40, alpha: 0.16),
        popupBackground: .white,
        popupBorder: UIColor(red: 0.91, green: 0.31, blue: 0.55, alpha: 0.25),
        swipeTrail: UIColor(red: 0.910, green: 0.310, blue: 0.545, alpha: 0.82),
        divider: UIColor(red: 0.60, green: 0.25, blue: 0.40, alpha: 0.10),
        showKeyBorders: true,
        keyOpacity: 0.92,
        usesPhotoBackground: false,
        backgroundDim: 0.0
    )

    static let cyberBase = KeyboardTheme(
        background: UIColor(red: 0.09, green: 0.06, blue: 0.18, alpha: 1.0),
        gradientColors: [
            UIColor(red: 0.09, green: 0.06, blue: 0.19, alpha: 1.0),
            UIColor(red: 0.18, green: 0.07, blue: 0.28, alpha: 1.0)
        ],
        toolbarBackground: UIColor.black.withAlphaComponent(0.24),
        keyBackground: UIColor(red: 0.20, green: 0.14, blue: 0.35, alpha: 0.82),
        keyHighlighted: UIColor(red: 0.33, green: 0.22, blue: 0.54, alpha: 0.95),
        specialKeyBackground: UIColor(red: 0.13, green: 0.09, blue: 0.24, alpha: 0.85),
        specialKeyHighlighted: UIColor(red: 0.25, green: 0.17, blue: 0.42, alpha: 0.95),
        accentBackground: UIColor(red: 0.659, green: 0.333, blue: 0.969, alpha: 1.0),
        accentHighlighted: UIColor(red: 0.55, green: 0.24, blue: 0.86, alpha: 1.0),
        keyText: UIColor(red: 0.96, green: 0.94, blue: 1.0, alpha: 1.0),
        secondaryText: UIColor(red: 0.74, green: 0.64, blue: 0.92, alpha: 1.0),
        accentText: .white,
        keyShadow: UIColor(white: 0.0, alpha: 0.38),
        popupBackground: UIColor(red: 0.24, green: 0.16, blue: 0.42, alpha: 1.0),
        popupBorder: UIColor(red: 0.75, green: 0.52, blue: 1.0, alpha: 0.30),
        swipeTrail: UIColor(red: 0.75, green: 0.52, blue: 1.0, alpha: 0.92),
        divider: UIColor(white: 1.0, alpha: 0.12),
        showKeyBorders: true,
        keyOpacity: 0.85,
        usesPhotoBackground: false,
        backgroundDim: 0.0
    )

    static let customPhotoBase = KeyboardTheme(
        background: .black,
        gradientColors: nil,
        toolbarBackground: UIColor.black.withAlphaComponent(0.26),
        keyBackground: UIColor(white: 0.12, alpha: 0.72),
        keyHighlighted: UIColor(white: 1.0, alpha: 0.34),
        specialKeyBackground: UIColor(white: 0.06, alpha: 0.68),
        specialKeyHighlighted: UIColor(white: 1.0, alpha: 0.28),
        accentBackground: UIColor(red: 0.259, green: 0.522, blue: 0.957, alpha: 1.0),
        accentHighlighted: UIColor(red: 0.18, green: 0.42, blue: 0.86, alpha: 1.0),
        keyText: .white,
        secondaryText: UIColor(white: 0.86, alpha: 0.92),
        accentText: .white,
        keyShadow: UIColor(white: 0.0, alpha: 0.45),
        popupBackground: UIColor(white: 0.15, alpha: 0.95),
        popupBorder: UIColor(white: 1.0, alpha: 0.22),
        swipeTrail: UIColor(red: 0.35, green: 0.68, blue: 1.0, alpha: 0.92),
        divider: UIColor(white: 1.0, alpha: 0.16),
        showKeyBorders: false,
        keyOpacity: 0.65,
        usesPhotoBackground: true,
        backgroundDim: 0.42
    )
}
