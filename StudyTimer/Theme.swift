import SwiftUI
import UIKit
import AudioToolbox

enum AppTheme {
    static let background = Color(hex: "#090A0F")
    static let card = Color(hex: "#12151E")
    static let cardElevated = Color(hex: "#171B26")
    static let border = Color(hex: "#1E2332")
    static let textPrimary = Color(hex: "#F3F4F6")
    static let textSecondary = Color(hex: "#9CA3AF")
    static let textMuted = Color(hex: "#6B7280")
    static let blue = Color(hex: "#3B82F6")
    static let green = Color(hex: "#10B981")
    static let amber = Color(hex: "#F59E0B")
    static let teal = Color(hex: "#14B8A6")
    static let danger = Color(hex: "#EF4444")

    static let paletteHex: [String] = [
        "#3B82F6", "#A855F7", "#06B6D4", "#10B981",
        "#F59E0B", "#EC4899", "#EF4444", "#6366F1"
    ]
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (59, 130, 246)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

enum Haptics {
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }

    static func playBreakChime() {
        AudioServicesPlaySystemSound(1013)
        notify(.success)
    }
}

enum TimeFormat {
    static func hms(_ totalSeconds: TimeInterval) -> String {
        let s = max(0, Int(totalSeconds))
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        return String(format: "%02d:%02d:%02d", h, m, sec)
    }

    static func ms(_ totalSeconds: TimeInterval) -> String {
        let s = max(0, Int(ceil(totalSeconds)))
        let m = s / 60
        let sec = s % 60
        return String(format: "%02d:%02d", m, sec)
    }

    static func human(_ totalSeconds: Int) -> String {
        let mins = Int((Double(totalSeconds) / 60.0).rounded())
        if mins < 60 {
            return "\(mins)m"
        }
        let h = mins / 60
        let m = mins % 60
        return m > 0 ? "\(h)h \(m)m" : "\(h)h"
    }

    static func hoursDecimal(_ totalSeconds: Int) -> String {
        String(format: "%.1fh", Double(totalSeconds) / 3600.0)
    }

    static func isoWeekStart(for date: Date, calendar: Calendar = .iso8601) -> Date {
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return calendar.date(from: comps) ?? calendar.startOfDay(for: date)
    }

    static func dayKey(_ date: Date) -> String {
        let cal = Calendar.current
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }
}

extension Calendar {
    static var iso8601: Calendar {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        return cal
    }
}
