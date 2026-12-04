import SwiftUI
import UIKit

enum DatalyTheme {
    static let background = Color(.systemBackground)
    static let pillSurface = Color(.secondarySystemBackground)
    static let elevatedSurface = Color(.tertiarySystemBackground)
    static let trackBackground = Color(.systemGray5)

    static let cellularGreen = Color(red: 0.13, green: 0.77, blue: 0.37)
    static let cellularGreenSoft = Color(red: 0.13, green: 0.77, blue: 0.37).opacity(0.24)
    static let wifiBlue = Color(red: 0.14, green: 0.50, blue: 0.96)
    static let neutralBarGray = Color(.systemGray3)
    static let gridLine = Color(.separator).opacity(0.45)

    static let warningAmber = Color(red: 0.95, green: 0.60, blue: 0.08)
    static let dangerRed = Color(red: 0.92, green: 0.26, blue: 0.26)

    static let primaryText = Color.primary
    static let secondaryText = Color.secondary
}
