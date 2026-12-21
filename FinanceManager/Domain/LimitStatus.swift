import Foundation

/// Статус лимита категории (п. 2.3, рис. 2.7):
/// меньше 80 % – норма, 80–99,9 % – предупреждение, ровно 100 % – лимит исчерпан, больше 100 % – превышение.
enum LimitStatus: String, Codable, CaseIterable, Sendable, Comparable {
    case normal
    case warning
    case exhausted
    case exceeded

    static let warningThreshold: Decimal = 80

    /// Статус считается по точным суммам, а не по округленному проценту:
    /// иначе 99,96 % после округления превратилось бы в «исчерпан».
    init(spent: Decimal, limit: Decimal) {
        guard limit > 0 else {
            self = spent > 0 ? .exceeded : .normal
            return
        }
        if spent > limit {
            self = .exceeded
        } else if spent == limit {
            self = .exhausted
        } else if spent * 100 >= limit * Self.warningThreshold {
            self = .warning
        } else {
            self = .normal
        }
    }

    var title: String {
        switch self {
        case .normal: "Норма"
        case .warning: "Предупреждение"
        case .exhausted: "Лимит исчерпан"
        case .exceeded: "Превышение"
        }
    }

    private var rank: Int {
        switch self {
        case .normal: 0
        case .warning: 1
        case .exhausted: 2
        case .exceeded: 3
        }
    }

    static func < (lhs: LimitStatus, rhs: LimitStatus) -> Bool { lhs.rank < rhs.rank }

    /// Уведомлять нужно только при переходе в более тяжелый статус (ФТ-10).
    /// Повторные траты в том же статусе уведомлений не вызывают.
    func shouldNotify(previous: LimitStatus?) -> Bool {
        guard self != .normal else { return false }
        guard let previous else { return true }
        return self > previous
    }
}
