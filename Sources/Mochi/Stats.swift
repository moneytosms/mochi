import Foundation

/// One day of history. Stored as a few bytes of JSON in UserDefaults.
struct DayStats: Codable, Equatable {
    var day: String       // yyyy-MM-dd, local time
    var taken = 0
    var skipped = 0
    var water = 0
}

/// Breaks taken/skipped, water and streak. Keeps only the last 14 days.
final class Stats: ObservableObject {
    static let shared = Stats()

    @Published private(set) var days: [DayStats] = []
    @Published private(set) var streak = 0

    private let key = "stats.v1"
    private let streakKey = "stats.streak"
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private init() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: key), let saved = try? JSONDecoder().decode([DayStats].self, from: data) {
            days = saved
        }
        streak = d.integer(forKey: streakKey)
    }

    static func dayString(_ date: Date = Date()) -> String { formatter.string(from: date) }
    static func date(_ day: String) -> Date? { formatter.date(from: day) }

    var today: DayStats {
        let id = Stats.dayString()
        return days.last(where: { $0.day == id }) ?? DayStats(day: id)
    }

    /// The last 7 days, oldest first, with empty days filled in.
    var week: [DayStats] {
        let cal = Calendar.current
        return (0..<7).reversed().map { offset in
            let date = cal.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            let id = Stats.dayString(date)
            return days.first(where: { $0.day == id }) ?? DayStats(day: id)
        }
    }

    func recordBreak(completed: Bool) {
        update {
            if completed { $0.taken += 1 } else { $0.skipped += 1 }
        }
        streak = completed ? streak + 1 : 0
        UserDefaults.standard.set(streak, forKey: streakKey)
    }

    func addWater(_ glasses: Int = 1) {
        update { $0.water = max(0, $0.water + glasses) }
    }

    private func update(_ change: (inout DayStats) -> Void) {
        let id = Stats.dayString()
        var list = days
        if let i = list.lastIndex(where: { $0.day == id }) {
            change(&list[i])
        } else {
            var fresh = DayStats(day: id)
            change(&fresh)
            list.append(fresh)
        }
        days = Array(list.suffix(14))
        if let data = try? JSONEncoder().encode(days) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
