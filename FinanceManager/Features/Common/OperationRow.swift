import SwiftUI

/// Данные строки операции для «Главной» и экрана «Операции».
struct OperationRowModel: Identifiable, Hashable {
    let id: UUID
    let title: String
    let subtitle: String
    let amount: Decimal
    let kind: OperationKind
    let icon: String
    let colorHex: String

    init(_ op: FinanceTransaction) {
        id = op.id
        kind = op.kind
        switch op.kind {
        case .transfer:
            title = "Перевод"
            icon = "arrow.left.arrow.right"
            colorHex = "#5B6070"
            subtitle = "\(op.date.dayMonth) · \(op.account?.name ?? "") → \(op.targetAccount?.name ?? "")"
        case .income, .expense:
            title = op.category?.name ?? "Без категории"
            icon = op.category?.icon ?? "questionmark"
            colorHex = op.category?.colorHex ?? "#5B6070"
            subtitle = [op.date.dayMonth, op.account?.name].compactMap { $0 }.joined(separator: " · ")
        }
        amount = op.kind == .expense ? -op.amount : op.amount
    }
}

struct OperationRow: View {
    let model: OperationRowModel
    var showsDivider = true

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(symbol: model.icon, colorHex: model.colorHex)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
                Text(model.subtitle).font(.system(size: 13)).foregroundStyle(Theme.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(model.kind == .transfer ? Money.number(model.amount) : Money.signed(model.amount))
                .font(.system(size: 15, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(model.kind == .income ? Theme.income : Theme.text)
                .lineLimit(1)
        }
        .padding(.vertical, 10)
        .overlay(alignment: .top) {
            if showsDivider { Rectangle().fill(Theme.divider).frame(height: 1) }
        }
        .accessibilityElement(children: .combine)
    }
}
