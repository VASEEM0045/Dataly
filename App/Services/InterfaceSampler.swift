import Foundation
import Darwin

/// Samples live OS network interface byte counters (`getifaddrs`) and kernel boot timestamp (`sysctl`).
public enum InterfaceSampler {
    public static func captureSample(at date: Date = Date()) -> InterfaceSample {
        let bootTs = readBootTimestamp(fallbackDate: date)
        let readings = readInterfaceCounters()
        return InterfaceSample(timestamp: date, bootTimestamp: bootTs, interfaces: readings)
    }

    private static func readBootTimestamp(fallbackDate: Date) -> TimeInterval {
        var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
        var bootTime = timeval()
        var size = MemoryLayout<timeval>.stride
        let status = sysctl(&mib, UInt32(mib.count), &bootTime, &size, nil, 0)
        if status == 0, bootTime.tv_sec > 0 {
            return TimeInterval(bootTime.tv_sec) + TimeInterval(bootTime.tv_usec) / 1_000_000.0
        }
        return fallbackDate.timeIntervalSince1970 - ProcessInfo.processInfo.systemUptime
    }

    private static func readInterfaceCounters() -> [InterfaceCounterReading] {
        var ifaddrPointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPointer) == 0, let firstAddr = ifaddrPointer else {
            return []
        }
        defer { freeifaddrs(firstAddr) }

        var byName: [String: InterfaceCounterReading] = [:]
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr

        while let ptr = cursor {
            let interface = ptr.pointee
            defer { cursor = interface.ifa_next }

            guard let addr = interface.ifa_addr,
                  addr.pointee.sa_family == UInt8(AF_LINK),
                  let nameCStr = interface.ifa_name,
                  let dataPtr = interface.ifa_data else {
                continue
            }

            let name = String(cString: nameCStr)
            let kind: NetworkKind
            if name.hasPrefix("pdp_ip") {
                kind = .cellular
            } else if name == "en0" {
                kind = .wifi
            } else {
                continue
            }

            let networkData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
            let rx = networkData.ifi_ibytes
            let tx = networkData.ifi_obytes

            // Sum if multiple AF_LINK entries share a name (rare), normally unique per interface.
            if let existing = byName[name] {
                byName[name] = InterfaceCounterReading(
                    name: name,
                    kind: kind,
                    rxBytes: existing.rxBytes &+ rx,
                    txBytes: existing.txBytes &+ tx
                )
            } else {
                byName[name] = InterfaceCounterReading(
                    name: name,
                    kind: kind,
                    rxBytes: rx,
                    txBytes: tx
                )
            }
        }

        return byName.values.sorted { $0.name < $1.name }
    }
}
