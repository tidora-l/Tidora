import Foundation

enum CatchMeasurementConverter {
    static func lengthInputToCm(_ text: String, system: MeasurementSystemPreference) -> Double? {
        guard let value = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)), value > 0 else {
            return nil
        }
        switch system {
        case .metric:
            return value
        case .imperial:
            return value * 2.54
        }
    }

    static func weightInputToKg(_ text: String, system: MeasurementSystemPreference) -> Double? {
        guard let value = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)), value > 0 else {
            return nil
        }
        switch system {
        case .metric:
            return value
        case .imperial:
            return value * 0.45359237
        }
    }

    static func lengthDisplay(cm: Double?, system: MeasurementSystemPreference) -> String? {
        guard let cm else { return nil }
        switch system {
        case .metric:
            return String(format: "%.1f cm", cm)
        case .imperial:
            return String(format: "%.1f in", cm / 2.54)
        }
    }

    static func weightDisplay(kg: Double?, system: MeasurementSystemPreference) -> String? {
        guard let kg else { return nil }
        switch system {
        case .metric:
            return String(format: "%.2f kg", kg)
        case .imperial:
            return String(format: "%.2f lb", kg / 0.45359237)
        }
    }

    static func lengthUnitLabel(system: MeasurementSystemPreference) -> String {
        system == .metric ? "cm" : "in"
    }

    static func weightUnitLabel(system: MeasurementSystemPreference) -> String {
        system == .metric ? "kg" : "lb"
    }

    static func lengthInputText(cm: Double, system: MeasurementSystemPreference) -> String {
        let value: Double
        switch system {
        case .metric:
            value = cm
        case .imperial:
            value = cm / 2.54
        }
        if abs(value.rounded() - value) < 0.05 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }
}
