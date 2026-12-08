import Foundation

/// Persists `PersistedUsageState` in the shared App Group container so the main app
/// and WidgetKit extension read and update the same usage history safely.
public final class SharedUsageStore {
    public static let shared = SharedUsageStore()
    public static let appGroupIdentifier = "group.com.vntm.datatracker"

    private let queue = DispatchQueue(label: "com.vntm.datatracker.store", qos: .utility)
    private let fileName = "usage_state.json"

    private var stateFileURL: URL {
        let fm = FileManager.default
        if let groupURL = fm.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupIdentifier) {
            return groupURL.appendingPathComponent(fileName)
        }
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        try? fm.createDirectory(at: appSupport, withIntermediateDirectories: true)
        return appSupport.appendingPathComponent(fileName)
    }

    private init() {}

    public func loadState() -> PersistedUsageState {
        queue.sync {
            readLocked()
        }
    }

    @discardableResult
    public func sampleAndUpdate(at date: Date = Date()) -> PersistedUsageState {
        let sample = InterfaceSampler.captureSample(at: date)
        return queue.sync {
            var state = readLocked()
            DeltaAccumulator.apply(sample: sample, to: &state)
            writeLocked(state)
            return state
        }
    }

    @discardableResult
    public func updateSettings(_ transform: (inout PlanSettings) -> Void) -> PersistedUsageState {
        queue.sync {
            var state = readLocked()
            transform(&state.settings)
            writeLocked(state)
            return state
        }
    }

    @discardableResult
    public func resetRecordedHistory() -> PersistedUsageState {
        let sample = InterfaceSampler.captureSample(at: Date())
        return queue.sync {
            let currentSettings = readLocked().settings
            var fresh = PersistedUsageState.empty
            fresh.settings = currentSettings
            fresh.settings.manualCellularOffsetBytes = 0
            fresh.settings.manualOffsetCycleStartTimestamp = nil
            DeltaAccumulator.apply(sample: sample, to: &fresh)
            writeLocked(fresh)
            return fresh
        }
    }

    @discardableResult
    public func restoreState(_ restored: PersistedUsageState) -> PersistedUsageState {
        let sample = InterfaceSampler.captureSample(at: Date())
        return queue.sync {
            var next = BackupCodec.sanitizedForRestore(restored)
            DeltaAccumulator.apply(sample: sample, to: &next)
            writeLocked(next)
            return next
        }
    }

    private func readLocked() -> PersistedUsageState {
        let url = stateFileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            return .empty
        }
        var coordinatedData: Data?
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordError: NSError?
        coordinator.coordinate(readingItemAt: url, options: [], error: &coordError) { readURL in
            coordinatedData = try? Data(contentsOf: readURL)
        }
        guard let data = coordinatedData ?? (try? Data(contentsOf: url)),
              let decoded = try? JSONDecoder().decode(PersistedUsageState.self, from: data) else {
            return .empty
        }
        return decoded
    }

    private func writeLocked(_ state: PersistedUsageState) {
        let url = stateFileURL
        guard let data = try? JSONEncoder().encode(state) else { return }
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordError: NSError?
        coordinator.coordinate(writingItemAt: url, options: .forReplacing, error: &coordError) { writeURL in
            try? data.write(to: writeURL, options: .atomic)
        }
        if coordError != nil {
            try? data.write(to: url, options: .atomic)
        }
    }
}
