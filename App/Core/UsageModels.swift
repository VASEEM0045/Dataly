import Foundation

public enum NetworkKind: String, Codable, CaseIterable {
    case cellular
    case wifi
}

public enum UsageFilter: String, CaseIterable {
    case all
    case cellular
    case wifi

    public var title: String {
        switch self {
        case .all: return "All"
        case .cellular: return "Mobile"
        case .wifi: return "Wi-Fi"
        }
    }
}

public enum UsageRange: String, CaseIterable {
    case today
    case thisMonth

    public var title: String {
        switch self {
        case .today: return "Today"
        case .thisMonth: return "Month"
        }
    }
}

public enum ChartDisplayStyle: String, CaseIterable {
    case graph
    case bars

    public var title: String {
        switch self {
        case .graph: return "Graph"
        case .bars: return "Bars"
        }
    }
}

public enum AppearanceMode: String, Codable, CaseIterable {
    case system
    case light
    case dark

    public var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public enum AppThemeStyle: String, Codable, CaseIterable {
    case classic
    case ocean
    case sunset
    case violet

    public var title: String {
        switch self {
        case .classic: return "Classic"
        case .ocean: return "Ocean Teal"
        case .sunset: return "Sunset Coral"
        case .violet: return "Midnight Violet"
        }
    }
}

public struct NotificationPreferences: Codable, Equatable {
    public var enabled: Bool
    public var threshold80Enabled: Bool
    public var threshold90Enabled: Bool
    public var threshold100Enabled: Bool
    public var paceAlertEnabled: Bool
    public var dailyCellularLimitGB: Double
    public var lastNotifiedCycleStartTimestamp: TimeInterval?
    public var notifiedMilestones: [String]

    public static let `default` = NotificationPreferences(
        enabled: false,
        threshold80Enabled: true,
        threshold90Enabled: true,
        threshold100Enabled: true,
        paceAlertEnabled: true,
        dailyCellularLimitGB: 0,
        lastNotifiedCycleStartTimestamp: nil,
        notifiedMilestones: []
    )

    public init(
        enabled: Bool = false,
        threshold80Enabled: Bool = true,
        threshold90Enabled: Bool = true,
        threshold100Enabled: Bool = true,
        paceAlertEnabled: Bool = true,
        dailyCellularLimitGB: Double = 0,
        lastNotifiedCycleStartTimestamp: TimeInterval? = nil,
        notifiedMilestones: [String] = []
    ) {
        self.enabled = enabled
        self.threshold80Enabled = threshold80Enabled
        self.threshold90Enabled = threshold90Enabled
        self.threshold100Enabled = threshold100Enabled
        self.paceAlertEnabled = paceAlertEnabled
        self.dailyCellularLimitGB = dailyCellularLimitGB
        self.lastNotifiedCycleStartTimestamp = lastNotifiedCycleStartTimestamp
        self.notifiedMilestones = notifiedMilestones
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        threshold80Enabled = try c.decodeIfPresent(Bool.self, forKey: .threshold80Enabled) ?? true
        threshold90Enabled = try c.decodeIfPresent(Bool.self, forKey: .threshold90Enabled) ?? true
        threshold100Enabled = try c.decodeIfPresent(Bool.self, forKey: .threshold100Enabled) ?? true
        paceAlertEnabled = try c.decodeIfPresent(Bool.self, forKey: .paceAlertEnabled) ?? true
        dailyCellularLimitGB = try c.decodeIfPresent(Double.self, forKey: .dailyCellularLimitGB) ?? 0
        lastNotifiedCycleStartTimestamp = try c.decodeIfPresent(TimeInterval.self, forKey: .lastNotifiedCycleStartTimestamp)
        notifiedMilestones = try c.decodeIfPresent([String].self, forKey: .notifiedMilestones) ?? []
    }
}

public struct InterfaceCounterReading: Codable, Equatable {
    public let name: String
    public let kind: NetworkKind
    public let rxBytes: UInt32
    public let txBytes: UInt32

    public var totalBytes32: UInt64 {
        UInt64(rxBytes) + UInt64(txBytes)
    }

    public init(name: String, kind: NetworkKind, rxBytes: UInt32, txBytes: UInt32) {
        self.name = name
        self.kind = kind
        self.rxBytes = rxBytes
        self.txBytes = txBytes
    }
}

public struct InterfaceSample: Equatable {
    public let timestamp: Date
    public let bootTimestamp: TimeInterval
    public let interfaces: [InterfaceCounterReading]

    public init(timestamp: Date, bootTimestamp: TimeInterval, interfaces: [InterfaceCounterReading]) {
        self.timestamp = timestamp
        self.bootTimestamp = bootTimestamp
        self.interfaces = interfaces
    }
}

public struct StoredCounter: Codable, Equatable {
    public let kind: NetworkKind
    public let rxBytes: UInt32
    public let txBytes: UInt32

    public init(kind: NetworkKind, rxBytes: UInt32, txBytes: UInt32) {
        self.kind = kind
        self.rxBytes = rxBytes
        self.txBytes = txBytes
    }
}

public struct HourlyBucket: Codable, Equatable {
    public let hourStartTimestamp: TimeInterval
    public var cellularBytes: UInt64
    public var wifiBytes: UInt64
    public var hasCatchUpGap: Bool

    public var hourStart: Date {
        Date(timeIntervalSince1970: hourStartTimestamp)
    }

    public var totalBytes: UInt64 {
        cellularBytes + wifiBytes
    }

    public init(
        hourStartTimestamp: TimeInterval,
        cellularBytes: UInt64 = 0,
        wifiBytes: UInt64 = 0,
        hasCatchUpGap: Bool = false
    ) {
        self.hourStartTimestamp = hourStartTimestamp
        self.cellularBytes = cellularBytes
        self.wifiBytes = wifiBytes
        self.hasCatchUpGap = hasCatchUpGap
    }
}

public struct PlanSettings: Codable, Equatable {
    public var carrierName: String
    public var planLimitGB: Double
    public var resetDay: Int
    public var manualCellularOffsetBytes: UInt64
    public var manualOffsetCycleStartTimestamp: TimeInterval?
    public var appearanceMode: AppearanceMode
    public var themeStyle: AppThemeStyle
    public var notifications: NotificationPreferences

    public static let `default` = PlanSettings(
        carrierName: "Mobile Plan",
        planLimitGB: 20.0,
        resetDay: 1,
        manualCellularOffsetBytes: 0,
        manualOffsetCycleStartTimestamp: nil,
        appearanceMode: .system,
        themeStyle: .classic,
        notifications: .default
    )

    public var planLimitBytes: UInt64 {
        guard planLimitGB > 0 else { return 0 }
        return UInt64((planLimitGB * DataUnits.bytesPerGB).rounded())
    }

    public init(
        carrierName: String,
        planLimitGB: Double,
        resetDay: Int,
        manualCellularOffsetBytes: UInt64 = 0,
        manualOffsetCycleStartTimestamp: TimeInterval? = nil,
        appearanceMode: AppearanceMode = .system,
        themeStyle: AppThemeStyle = .classic,
        notifications: NotificationPreferences = .default
    ) {
        self.carrierName = carrierName
        self.planLimitGB = planLimitGB
        self.resetDay = resetDay
        self.manualCellularOffsetBytes = manualCellularOffsetBytes
        self.manualOffsetCycleStartTimestamp = manualOffsetCycleStartTimestamp
        self.appearanceMode = appearanceMode
        self.themeStyle = themeStyle
        self.notifications = notifications
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        carrierName = try c.decodeIfPresent(String.self, forKey: .carrierName) ?? "Mobile Plan"
        planLimitGB = try c.decodeIfPresent(Double.self, forKey: .planLimitGB) ?? 20.0
        resetDay = try c.decodeIfPresent(Int.self, forKey: .resetDay) ?? 1
        manualCellularOffsetBytes = try c.decodeIfPresent(UInt64.self, forKey: .manualCellularOffsetBytes) ?? 0
        manualOffsetCycleStartTimestamp = try c.decodeIfPresent(TimeInterval.self, forKey: .manualOffsetCycleStartTimestamp)
        appearanceMode = try c.decodeIfPresent(AppearanceMode.self, forKey: .appearanceMode) ?? .system
        themeStyle = try c.decodeIfPresent(AppThemeStyle.self, forKey: .themeStyle) ?? .classic
        notifications = try c.decodeIfPresent(NotificationPreferences.self, forKey: .notifications) ?? .default
    }
}

public struct PersistedUsageState: Codable, Equatable {
    public var settings: PlanSettings
    public var hourlyBuckets: [HourlyBucket]
    public var lastBootTimestamp: TimeInterval?
    public var lastInterfaceCounters: [String: StoredCounter]
    public var lastSampleTimestamp: TimeInterval?
    public var firstRecordedTimestamp: TimeInterval?
    public var latestSinceBootCellularBytes: UInt64
    public var latestSinceBootWifiBytes: UInt64

    public static let empty = PersistedUsageState(
        settings: .default,
        hourlyBuckets: [],
        lastBootTimestamp: nil,
        lastInterfaceCounters: [:],
        lastSampleTimestamp: nil,
        firstRecordedTimestamp: nil,
        latestSinceBootCellularBytes: 0,
        latestSinceBootWifiBytes: 0
    )

    public var lastSampleDate: Date? {
        lastSampleTimestamp.map { Date(timeIntervalSince1970: $0) }
    }

    public var firstRecordedDate: Date? {
        firstRecordedTimestamp.map { Date(timeIntervalSince1970: $0) }
    }

    public init(
        settings: PlanSettings,
        hourlyBuckets: [HourlyBucket],
        lastBootTimestamp: TimeInterval?,
        lastInterfaceCounters: [String: StoredCounter],
        lastSampleTimestamp: TimeInterval?,
        firstRecordedTimestamp: TimeInterval?,
        latestSinceBootCellularBytes: UInt64,
        latestSinceBootWifiBytes: UInt64
    ) {
        self.settings = settings
        self.hourlyBuckets = hourlyBuckets
        self.lastBootTimestamp = lastBootTimestamp
        self.lastInterfaceCounters = lastInterfaceCounters
        self.lastSampleTimestamp = lastSampleTimestamp
        self.firstRecordedTimestamp = firstRecordedTimestamp
        self.latestSinceBootCellularBytes = latestSinceBootCellularBytes
        self.latestSinceBootWifiBytes = latestSinceBootWifiBytes
    }
}
