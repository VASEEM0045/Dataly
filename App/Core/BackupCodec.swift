import Foundation

public struct DatalyBackupPayload: Codable, Equatable {
    public let schemaVersion: Int
    public let exportedAtTimestamp: TimeInterval
    public let appIdentifier: String
    public let state: PersistedUsageState

    public var exportedAt: Date {
        Date(timeIntervalSince1970: exportedAtTimestamp)
    }

    public init(
        schemaVersion: Int = 1,
        exportedAtTimestamp: TimeInterval,
        appIdentifier: String = "com.vntm.datatracker",
        state: PersistedUsageState
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAtTimestamp = exportedAtTimestamp
        self.appIdentifier = appIdentifier
        self.state = state
    }
}

public enum BackupError: Error, LocalizedError {
    case invalidData
    case unsupportedVersion(Int)

    public var errorDescription: String? {
        switch self {
        case .invalidData:
            return "The selected file is not a valid Dataly backup."
        case .unsupportedVersion(let version):
            return "Unsupported backup schema version (\(version))."
        }
    }
}

/// Pure-Foundation backup encoder/decoder for reinstall/uninstall safety.
public enum BackupCodec {
    public static let currentSchemaVersion = 1

    public static func encodeJSON(state: PersistedUsageState, at date: Date = Date()) throws -> Data {
        let payload = DatalyBackupPayload(
            schemaVersion: currentSchemaVersion,
            exportedAtTimestamp: date.timeIntervalSince1970,
            appIdentifier: "com.vntm.datatracker",
            state: state
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(payload)
    }

    /// Decodes a backup payload and resets device-specific OS counter anchors so live tracking
    /// resumes cleanly after a reinstall or device transfer without double-counting boot bytes.
    public static func decodeJSON(from data: Data) throws -> PersistedUsageState {
        let decoder = JSONDecoder()
        if let payload = try? decoder.decode(DatalyBackupPayload.self, from: data) {
            guard payload.schemaVersion >= 1 && payload.schemaVersion <= currentSchemaVersion else {
                throw BackupError.unsupportedVersion(payload.schemaVersion)
            }
            return sanitizedForRestore(payload.state)
        }
        // Fallback: also allow importing raw PersistedUsageState JSON directly
        if let rawState = try? decoder.decode(PersistedUsageState.self, from: data) {
            return sanitizedForRestore(rawState)
        }
        throw BackupError.invalidData
    }

    public static func sanitizedForRestore(_ state: PersistedUsageState) -> PersistedUsageState {
        var restored = state
        restored.lastBootTimestamp = nil
        restored.lastInterfaceCounters = [:]
        restored.latestSinceBootCellularBytes = 0
        restored.latestSinceBootWifiBytes = 0
        restored.hourlyBuckets = restored.hourlyBuckets.sorted { $0.hourStartTimestamp < $1.hourStartTimestamp }
        return restored
    }

    /// Exports daily aggregated usage to CSV for spreadsheets or offline archiving.
    public static func exportCSV(
        state: PersistedUsageState,
        calendar: Calendar = .current
    ) -> String {
        let daily = UsageAnalytics.dailyHistory(for: state, calendar: calendar)
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"

        var lines = ["Date,MobileBytes,WiFiBytes,TotalBytes,MobileMB,WiFiMB,TotalMB,ContainsCatchUpGap"]
        for entry in daily.reversed() {
            let dateStr = formatter.string(from: entry.date)
            let mobMB = String(format: "%.2f", Double(entry.cellularBytes) / DataUnits.bytesPerMB)
            let wifiMB = String(format: "%.2f", Double(entry.wifiBytes) / DataUnits.bytesPerMB)
            let totMB = String(format: "%.2f", Double(entry.totalBytes) / DataUnits.bytesPerMB)
            lines.append("\(dateStr),\(entry.cellularBytes),\(entry.wifiBytes),\(entry.totalBytes),\(mobMB),\(wifiMB),\(totMB),\(entry.hasCatchUpGap)")
        }
        return lines.joined(separator: "\n")
    }
}
