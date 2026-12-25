import Foundation

/// Период аналитики (ФТ-07): месяц, календарный год или даты, выбранные пользователем.
/// Границы – полуинтервал [start, end) в календаре и часовом поясе пользователя.
struct AnalyticsPeriod: Sendable, Hashable {
    enum Scope: String, CaseIterable, Identifiable, Sendable {
        case month, year, custom
        var id: String { rawValue }
        var title: String {
            switch self {
            case .month: "Месяц"
            case .year: "Год"
            case .custom: "Период"
            }
        }
    }

    let scope: Scope
    let start: Date
    let end: Date

    static func month(containing date: Date, calendar: Calendar = .current) -> AnalyticsPeriod {
        let month = MonthInterval(containing: date, calendar: calendar)
        return AnalyticsPeriod(scope: .month, start: month.start, end: month.end)
    }

    static func year(containing date: Date, calendar: Calendar = .current) -> AnalyticsPeriod {
        let interval = calendar.dateInterval(of: .year, for: date) ?? DateInterval(start: date, duration: 0)
        return AnalyticsPeriod(scope: .year, start: interval.start, end: interval.end)
    }

    /// Свой период: с начала дня `from` до конца дня `to` включительно. Даты можно передать в любом порядке.
    static func custom(from: Date, to: Date, calendar: Calendar = .current) -> AnalyticsPeriod {
        let first = calendar.startOfDay(for: min(from, to))
        let lastDay = calendar.startOfDay(for: max(from, to))
        let end = calendar.date(byAdding: .day, value: 1, to: lastDay) ?? lastDay
        return AnalyticsPeriod(scope: .custom, start: first, end: end)
    }

    /// Предыдущий период той же длины: прошлый месяц, прошлый год или столько же дней перед началом.
    func previous(calendar: Calendar = .current) -> AnalyticsPeriod {
        switch scope {
        case .month:
            return .month(containing: calendar.date(byAdding: .day, value: -1, to: start) ?? start, calendar: calendar)
        case .year:
            return .year(containing: calendar.date(byAdding: .day, value: -1, to: start) ?? start, calendar: calendar)
        case .custom:
            let days = dayCount(calendar: calendar)
            let newStart = calendar.date(byAdding: .day, value: -days, to: start) ?? start
            return AnalyticsPeriod(scope: .custom, start: newStart, end: start)
        }
    }

    /// Следующий период (для стрелок у месяца и года).
    func next(calendar: Calendar = .current) -> AnalyticsPeriod {
        switch scope {
        case .month: .month(containing: end, calendar: calendar)
        case .year: .year(containing: end, calendar: calendar)
        case .custom: self
        }
    }

    func contains(_ date: Date) -> Bool { date >= start && date < end }

    func dayCount(calendar: Calendar = .current) -> Int {
        max(1, calendar.dateComponents([.day], from: start, to: end).day ?? 1)
    }

    /// Месяцы, которые показывает столбчатая диаграмма (ФТ-08): для месяца – полгода до него включительно,
    /// для года – 12 месяцев этого года, для своего периода – месяцы, которые он задевает (не больше 12).
    func chartMonths(calendar: Calendar = .current) -> [MonthInterval] {
        switch scope {
        case .month:
            var months = [MonthInterval(containing: start, calendar: calendar)]
            while months.count < 6 { months.insert(months[0].previous(calendar: calendar), at: 0) }
            return months
        case .year, .custom:
            var months: [MonthInterval] = []
            var cursor = MonthInterval(containing: start, calendar: calendar)
            while cursor.start < end && months.count < 12 {
                months.append(cursor)
                cursor = MonthInterval(containing: cursor.end, calendar: calendar)
            }
            return months
        }
    }
}
