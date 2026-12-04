import Foundation

/// Byte formatting and chart scale utilities using decimal SI units (1 GB = 1,000,000,000 bytes),
/// matching iOS Settings > Cellular and carrier billing conventions.
public enum DataUnits {
    public static let bytesPerKB: Double = 1_000
    public static let bytesPerMB: Double = 1_000_000
    public static let bytesPerGB: Double = 1_000_000_000

    public struct FormattedValue: Equatable {
        public let number: String
        public let unit: String

        public var combined: String {
            "\(number) \(unit)"
        }

        public init(number: String, unit: String) {
            self.number = number
            self.unit = unit
        }
    }

    /// Formats a byte count into a separate numeric string and unit label for large hero readouts.
    public static func format(_ bytes: UInt64) -> FormattedValue {
        let value = Double(bytes)
        if value >= bytesPerGB {
            let gb = value / bytesPerGB
            let formatted: String
            if gb >= 100 {
                formatted = String(format: "%.0f", gb)
            } else {
                formatted = formatOneDecimal(gb)
            }
            return FormattedValue(number: formatted, unit: "GB")
        } else if value >= bytesPerMB {
            let mb = value / bytesPerMB
            let formatted: String
            if mb >= 10 {
                formatted = String(format: "%.0f", mb)
            } else {
                formatted = formatOneDecimal(mb)
            }
            return FormattedValue(number: formatted, unit: "MB")
        } else if value >= bytesPerKB {
            let kb = value / bytesPerKB
            return FormattedValue(number: String(format: "%.0f", kb), unit: "KB")
        } else if bytes == 0 {
            return FormattedValue(number: "0", unit: "MB")
        } else {
            return FormattedValue(number: "\(bytes)", unit: "B")
        }
    }

    /// Formats gigabytes (e.g. plan cap or remaining balance) into a clean string like "23 GB" or "11.1 GB".
    public static func formatGB(_ gigabytes: Double) -> FormattedValue {
        let clamped = max(0, gigabytes)
        let bytes = UInt64((clamped * bytesPerGB).rounded())
        return format(bytes)
    }

    private static func formatOneDecimal(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", rounded)
        }
        return String(format: "%.1f", rounded)
    }

    /// Computes clean Y-axis tick values (e.g. [0, 200 MB, 400 MB, 600 MB] or [0, 10 GB, 20 GB, 30 GB])
    /// for a given maximum byte value.
    public static func niceByteScale(maxBytes: UInt64, targetSteps: Int = 3) -> (ceilingBytes: UInt64, ticks: [UInt64]) {
        let steps = max(2, targetSteps)
        let effectiveMax = max(maxBytes, 300_000_000) // minimum 300 MB ceiling for readable empty/low charts
        let rawStep = Double(effectiveMax) / Double(steps)

        let niceStepBytes = niceStep(for: rawStep)
        let ceiling = niceStepBytes * UInt64(steps)
        let ticks = (1...steps).map { niceStepBytes * UInt64($0) }
        return (ceiling, ticks)
    }

    /// Computes clean Y-axis scale for gigabyte burn-down charts (e.g. 10 GB, 20 GB, 30 GB).
    public static func niceGBScale(maxGB: Double, targetSteps: Int = 3) -> (ceilingGB: Double, ticksGB: [Double]) {
        let steps = max(2, targetSteps)
        let effectiveMax = max(maxGB, 3.0)
        let rawStep = effectiveMax / Double(steps)
        let magnitude = pow(10.0, floor(log10(rawStep)))
        let normalized = rawStep / magnitude
        let niceNormalized: Double
        if normalized <= 1.0 {
            niceNormalized = 1.0
        } else if normalized <= 2.0 {
            niceNormalized = 2.0
        } else if normalized <= 5.0 {
            niceNormalized = 5.0
        } else {
            niceNormalized = 10.0
        }
        let step = niceNormalized * magnitude
        let ceiling = step * Double(steps)
        let ticks = (1...steps).map { step * Double($0) }
        return (ceiling, ticks)
    }

    private static func niceStep(for rawValue: Double) -> UInt64 {
        let safe = max(1_000_000, rawValue) // at least 1 MB step
        let magnitude = pow(10.0, floor(log10(safe)))
        let normalized = safe / magnitude
        let factor: Double
        if normalized <= 1.0 {
            factor = 1.0
        } else if normalized <= 2.0 {
            factor = 2.0
        } else if normalized <= 5.0 {
            factor = 5.0
        } else {
            factor = 10.0
        }
        return UInt64((factor * magnitude).rounded())
    }
}
