import Foundation

enum DateHelpers {
    static var calendar: Calendar {
        var cal = Calendar.current
        cal.firstWeekday = 1 // Monday
        return cal
    }

    static func startOfWeek(for date: Date) -> Date {
        calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date))!
    }

    static func endOfWeek(for date: Date) -> Date {
        calendar.date(byAdding: .day, value: 6, to: startOfWeek(for: date))!
    }

    static func datesInWeek(for date: Date) -> [Date] {
        let start = startOfWeek(for: date)
        return (0..<7).map { calendar.date(byAdding: .day, value: $0, to: start)! }
    }

    static func formatShiftTime(_ timeString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        // Attempt time-only formatting
        let parts = timeString.split(separator: ":")
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1])
        else { return timeString }

        let isPM = hour >= 12
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        let suffix = isPM ? "PM" : "AM"
        return String(format: "%d:%02d %@", displayHour, minute, suffix)
    }
}
