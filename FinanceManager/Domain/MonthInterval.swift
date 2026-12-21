import Foundation

/// Границы месяца по календарю и часовому поясу пользователя (п. 2.3).
struct MonthInterval: Sendable, Hashable {
    let start: Date
    let end: Date

    init(containing date: Date, calendar: Calendar = .current) {
        let interval = calendar.dateInterval(of: .month, for: date) ?? DateInterval(start: date, duration: 0)
        start = interval.start
        end = interval.end
    }

    func previous(calendar: Calendar = .current) -> MonthInterval {
        let day = calendar.date(byAdding: .day, value: -1, to: start) ?? start
        return MonthInterval(containing: day, calendar: calendar)
    }

    func contains(_ date: Date) -> Bool { date >= start && date < end }

    func daysCount(calendar: Calendar = .current) -> Int {
        calendar.range(of: .day, in: .month, for: start)?.count ?? 30
    }

    /// Сколько дней месяца прошло на дату `today`, включая сегодняшний.
    func daysPassed(until today: Date, calendar: Calendar = .current) -> Int {
        if today < start { return 0 }
        if today >= end { return daysCount(calendar: calendar) }
        return calendar.component(.day, from: today)
    }
}
