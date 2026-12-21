import SwiftUI
import UIKit

// MARK: - Palette (UIKit, dynamic light/dark)

/// Raw dynamic colors. Light mode is warm paper and ink; dark mode is a warm
/// espresso "listening room" with cream text (never pure white on black).
enum Palette {
    static let paper = UIColor.dynamic(light: 0xF4EFE6, dark: 0x1C1915)
    static let paperRaised = UIColor.dynamic(light: 0xFBF8F2, dark: 0x26221D)
    static let paperSunken = UIColor.dynamic(light: 0xEBE4D8, dark: 0x15130F)
    static let ink = UIColor.dynamic(light: 0x1F1B16, dark: 0xEFE6D6)
    static let inkSecondary = UIColor.dynamic(light: 0x5F574D, dark: 0xB8AD99)
    static let inkTertiary = UIColor.dynamic(light: 0x9A9184, dark: 0x7F7568)
    static let accent = UIColor.dynamic(light: 0xC4532F, dark: 0xD9774F)
    static let rule = UIColor.dynamic(light: 0xD9D0C1, dark: 0x3A342C)
    static let tape = UIColor.dynamic(light: 0xE9DCBC, dark: 0x5C5140)
    static let tapeInk = UIColor.dynamic(light: 0x3A3127, dark: 0xEFE6D6)
    static let sticky = UIColor.dynamic(light: 0xF8EBAE, dark: 0xD8C77E)
    static let stickyInk = UIColor.dynamic(light: 0x2A2418, dark: 0x1F1B16)
}

// MARK: - Theme (SwiftUI)

enum Theme {
    static let paper = Color(uiColor: Palette.paper)
    static let paperRaised = Color(uiColor: Palette.paperRaised)
    static let paperSunken = Color(uiColor: Palette.paperSunken)
    static let ink = Color(uiColor: Palette.ink)
    static let inkSecondary = Color(uiColor: Palette.inkSecondary)
    static let inkTertiary = Color(uiColor: Palette.inkTertiary)
    static let accent = Color(uiColor: Palette.accent)
    static let rule = Color(uiColor: Palette.rule)
    static let tape = Color(uiColor: Palette.tape)
    static let tapeInk = Color(uiColor: Palette.tapeInk)
    static let sticky = Color(uiColor: Palette.sticky)
    static let stickyInk = Color(uiColor: Palette.stickyInk)
    static let vinyl = Color(hex: 0x141210)

    static let screenPadding: CGFloat = 20
    static let cardRadius: CGFloat = 14
    static let coverRadius: CGFloat = 4
}

// MARK: - Typography

/// Serif = Apple's "New York" (built into iOS, no font files needed).
/// All styles are based on text styles so they scale with Dynamic Type.
extension Font {
    static let crateDisplay = Font.system(.largeTitle, design: .serif, weight: .bold)
    static let crateTitle = Font.system(.title, design: .serif, weight: .bold)
    static let crateTitle2 = Font.system(.title2, design: .serif, weight: .semibold)
    static let crateHeadline = Font.system(.title3, design: .serif, weight: .semibold)
    static let crateSerifBody = Font.system(.body, design: .serif)
    static let crateNote = Font.system(.body, design: .serif).italic()
    static let crateTileTitle = Font.system(.subheadline, design: .serif, weight: .semibold)
    static let crateLabel = Font.system(.caption, design: .default, weight: .medium)
    static let crateMono = Font.system(.caption2, design: .monospaced)
}

// MARK: - Color helpers

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

// MARK: - UIKit appearance (tab bar, nav bar, segmented controls)

enum CrateAppearance {
    static func configureUIKit() {
        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = Palette.paperRaised
        tab.shadowColor = Palette.rule
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        let nav = UINavigationBarAppearance()
        nav.configureWithTransparentBackground()
        nav.titleTextAttributes = [
            .font: serif(size: 17, weight: .semibold),
            .foregroundColor: Palette.ink,
        ]
        nav.largeTitleTextAttributes = [
            .font: serif(size: 34, weight: .bold),
            .foregroundColor: Palette.ink,
        ]
        let navScrolled = UINavigationBarAppearance()
        navScrolled.configureWithDefaultBackground()
        navScrolled.backgroundColor = Palette.paper.withAlphaComponent(0.92)
        navScrolled.shadowColor = Palette.rule
        navScrolled.titleTextAttributes = nav.titleTextAttributes
        navScrolled.largeTitleTextAttributes = nav.largeTitleTextAttributes
        UINavigationBar.appearance().standardAppearance = navScrolled
        UINavigationBar.appearance().compactAppearance = navScrolled
        UINavigationBar.appearance().scrollEdgeAppearance = nav

        let segmented = UISegmentedControl.appearance()
        segmented.selectedSegmentTintColor = Palette.accent
        segmented.backgroundColor = Palette.paperSunken
        segmented.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 14, weight: .semibold)], for: .selected)
        segmented.setTitleTextAttributes([.foregroundColor: Palette.inkSecondary, .font: UIFont.systemFont(ofSize: 14, weight: .medium)], for: .normal)
    }

    static func serif(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }
}

// MARK: - Formatting

enum CrateFormat {
    static let stampDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd·MM·yy"
        return formatter
    }()

    static func catalog(_ number: Int) -> String {
        String(format: "No. %03d", number)
    }

    static func duration(_ seconds: Int) -> String {
        "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }

    static func totalMinutes(_ seconds: Int) -> String {
        "\(Int((Double(seconds) / 60).rounded())) min"
    }

    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day().year())
    }

    static func monthYear(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year())
    }
}

// MARK: - Deterministic randomness (for covers, grain and tag tilt)

struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension String {
    /// A hash that is stable across launches (Swift's `hashValue` is not).
    var stableHash: Int {
        unicodeScalars.reduce(5381) { (($0 << 5) &+ $0) &+ Int($1.value) } & 0x7FFF_FFFF
    }
}
