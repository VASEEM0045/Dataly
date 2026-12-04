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
        case .thisMonth: return "This Month"
        }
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

    public static let `default` = PlanSettings(
        carrierName: "Mobile Plan",
        planLimitGB: 20.0,
        resetDay: 1,
        manualCellularOffsetBytes: 0,
        manualOffsetCycleStartTimestamp: nil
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
        manualOffsetCycleStartTimestamp: TimeInterval? = nil
    ) {
        self.carrierName = carrierName
        self.planLimitGB = planLimitGB
        self.resetDay = resetDay
        self.manualCellularOffsetBytes = manualCellularOffsetBytes
        self.manualOffsetCycleStartTimestamp = manualOffsetCycleStartTimestamp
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
