import SwiftUI

/// What the light is doing at a given time: the sun or moon's place, and the tint over the garden.
struct SkyModel {
    let date: Date

    private var hour: Double {
        let c = Calendar.current
        return Double(c.component(.hour, from: date)) + Double(c.component(.minute, from: date)) / 60.0
    }

    enum Band { case night, dawn, day, dusk }

    var band: Band {
        switch hour {
        case 5..<8:   return .dawn
        case 8..<17:  return .day
        case 17..<20: return .dusk
        default:      return .night
        }
    }

    var isMoon: Bool { band == .night }

    /// Sky gradient (top, bottom) — gentle pastel washes.
    var sky: (top: Color, bottom: Color) {
        switch band {
        case .dawn:  return (Color(red: 0.99, green: 0.86, blue: 0.78), Color(red: 0.99, green: 0.94, blue: 0.86))
        case .day:   return (Color(red: 0.86, green: 0.92, blue: 0.95), Color(red: 0.97, green: 0.95, blue: 0.90))
        case .dusk:  return (Color(red: 0.98, green: 0.82, blue: 0.66), Color(red: 0.98, green: 0.92, blue: 0.83))
        case .night: return (Color(red: 0.82, green: 0.83, blue: 0.90), Color(red: 0.93, green: 0.92, blue: 0.94))
        }
    }

    var celestialColor: Color {
        switch band {
        case .day:   return Color(red: 0.97, green: 0.78, blue: 0.34)
        case .dawn, .dusk: return Color(red: 0.96, green: 0.65, blue: 0.36)
        case .night: return Color(red: 0.95, green: 0.95, blue: 0.99)
        }
    }

    /// Scene-wide color grade laid over every layer (multiply blend, kept pastel so
    /// the storybook look survives). Opacity is the strength dial.
    var gradeColor: Color {
        switch band {
        case .dawn:  return Color(red: 1.00, green: 0.88, blue: 0.78)
        case .day:   return Color(red: 1.00, green: 0.99, blue: 0.94)
        case .dusk:  return Color(red: 1.00, green: 0.84, blue: 0.68)
        case .night: return Color(red: 0.78, green: 0.80, blue: 0.94)
        }
    }

    var gradeOpacity: Double {
        switch band {
        case .dawn:  return 0.30
        case .day:   return 0.12
        case .dusk:  return 0.34
        case .night: return 0.45
        }
    }

    /// Position of the sun/moon as fractions of the available area (x: 0 left…1 right,
    /// y: 0 top…1 lower). Arc peaks high mid-passage.
    var celestialPosition: (x: Double, y: Double) {
        let t: Double
        if isMoon {
            // Night spans 20:00 → 06:00 (10h).
            let nh = hour >= 20 ? hour - 20 : hour + 4
            t = min(max(nh / 10.0, 0), 1)
        } else {
            // Daylight 06:00 → 20:00 (14h).
            t = min(max((hour - 6) / 14.0, 0), 1)
        }
        let x = 0.14 + t * 0.72
        let y = 0.34 - sin(.pi * t) * 0.22
        return (x, y)
    }
}
