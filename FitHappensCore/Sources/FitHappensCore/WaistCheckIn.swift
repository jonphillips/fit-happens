import Foundation

public enum WaistCheckIn {
  public static func weekStart(containing date: Date, calendar: Calendar) -> Date? {
    let day = calendar.startOfDay(for: date)
    let weekday = calendar.component(.weekday, from: day)
    let daysSinceWednesday = (weekday - 4 + 7) % 7
    return calendar.date(byAdding: .day, value: -daysSinceWednesday, to: day)
  }

  public static func isDue(
    now: Date, latestWaist: HealthWaist?, skippedWeek: String?, calendar: Calendar
  ) -> Bool {
    guard let weekStart = weekStart(containing: now, calendar: calendar) else {
      return false
    }
    guard latestWaist.map({ $0.date < weekStart }) ?? true else {
      return false
    }
    return skippedWeek != dayString(for: weekStart, calendar: calendar)
  }

  public static func dayString(for date: Date, calendar: Calendar) -> String {
    let components = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
  }
}
