import SwiftUI
import UIKit

struct DatalyPalette {
    let style: AppThemeStyle
    let cellularAccent: Color
    let wifiAccent: Color
    let projectionAccent: Color
    let warningAccent: Color
    let dangerAccent: Color

    var background: Color { Color(.systemBackground) }
    var pillSurface: Color { Color(.secondarySystemBackground) }
    var elevatedSurface: Color { Color(.tertiarySystemBackground) }
    var trackBackground: Color { Color(.systemGray5) }
    var neutralBarGray: Color { Color(.systemGray3) }
    var gridLine: Color { Color(.separator).opacity(0.45) }
    var primaryText: Color { Color.primary }
    var secondaryText: Color { Color.secondary }

    static func forStyle(_ style: AppThemeStyle) -> DatalyPalette {
        switch style {
        case .classic:
            return DatalyPalette(
                style: .classic,
                cellularAccent: Color(red: 0.13, green: 0.77, blue: 0.37),
                wifiAccent: Color(red: 0.14, green: 0.50, blue: 0.96),
                projectionAccent: Color(red: 0.45, green: 0.36, blue: 0.94),
                warningAccent: Color(red: 0.95, green: 0.60, blue: 0.08),
                dangerAccent: Color(red: 0.92, green: 0.26, blue: 0.26)
            )
        case .ocean:
            return DatalyPalette(
                style: .ocean,
                cellularAccent: Color(red: 0.06, green: 0.72, blue: 0.65),
                wifiAccent: Color(red: 0.05, green: 0.43, blue: 0.85),
                projectionAccent: Color(red: 0.16, green: 0.63, blue: 0.95),
                warningAccent: Color(red: 0.95, green: 0.60, blue: 0.08),
                dangerAccent: Color(red: 0.90, green: 0.28, blue: 0.32)
            )
        case .sunset:
            return DatalyPalette(
                style: .sunset,
                cellularAccent: Color(red: 0.96, green: 0.44, blue: 0.26),
                wifiAccent: Color(red: 0.34, green: 0.36, blue: 0.88),
                projectionAccent: Color(red: 0.88, green: 0.29, blue: 0.56),
                warningAccent: Color(red: 0.95, green: 0.65, blue: 0.12),
                dangerAccent: Color(red: 0.88, green: 0.20, blue: 0.24)
            )
        case .violet:
            return DatalyPalette(
                style: .violet,
                cellularAccent: Color(red: 0.58, green: 0.34, blue: 0.96),
                wifiAccent: Color(red: 0.08, green: 0.74, blue: 0.86),
                projectionAccent: Color(red: 0.85, green: 0.36, blue: 0.88),
                warningAccent: Color(red: 0.96, green: 0.64, blue: 0.14),
                dangerAccent: Color(red: 0.94, green: 0.28, blue: 0.35)
            )
        }
    }
}

private struct DatalyPaletteKey: EnvironmentKey {
    static let defaultValue = DatalyPalette.forStyle(.classic)
}

extension EnvironmentValues {
    var datalyPalette: DatalyPalette {
        get { self[DatalyPaletteKey.self] }
        set { self[DatalyPaletteKey.self] = newValue }
    }
}

enum DatalyTheme {
    static let background = Color(.systemBackground)
    static let pillSurface = Color(.secondarySystemBackground)
    static let elevatedSurface = Color(.tertiarySystemBackground)
    static let trackBackground = Color(.systemGray5)

    static let cellularGreen = Color(red: 0.13, green: 0.77, blue: 0.37)
    static let wifiBlue = Color(red: 0.14, green: 0.50, blue: 0.96)
    static let neutralBarGray = Color(.systemGray3)
    static let gridLine = Color(.separator).opacity(0.45)

    static let warningAmber = Color(red: 0.95, green: 0.60, blue: 0.08)
    static let dangerRed = Color(red: 0.92, green: 0.26, blue: 0.26)

    static let primaryText = Color.primary
    static let secondaryText = Color.secondary
}
