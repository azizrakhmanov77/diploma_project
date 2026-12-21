import SwiftUI

/// Макет Budget: итог месяца, сводка по статусам, лимиты категорий, правило 50/30/20.
struct BudgetView: View {
    @State private var viewModel: BudgetViewModel
    @State private var isEditing = false
    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: BudgetViewModel(container: container))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                monthHeader
                if viewModel.hasLimits {
                    heroCard
                    summaryGrid
                    limitsCard
                } else {
                    emptyCard
                }
                ruleCard
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .navigationTitle("Бюджет")
        .toolbar { Button("Изменить лимиты") { isEditing = true } }
        .sheet(isPresented: $isEditing) { LimitsEditView(container: container, month: viewModel.month) }
        .task(id: container.revision) { viewModel.load() }
    }

    private var monthHeader: some View {
        HStack {
            Button { viewModel.showPreviousMonth() } label: { Image(systemName: "chevron.left") }
                .accessibilityLabel("Предыдущий месяц")
            Spacer()
            Text(viewModel.month.start.monthYear).font(.system(size: 16, weight: .semibold))
            Spacer()
            Button { viewModel.showNextMonth() } label: { Image(systemName: "chevron.right") }
                .disabled(viewModel.isCurrentMonth)
                .accessibilityLabel("Следующий месяц")
        }
        .foregroundStyle(Theme.text)
    }

    private var heroCard: some View {
        let report = viewModel.report
        return VStack(alignment: .leading, spacing: 10) {
            Text("\(viewModel.month.start.monthYear) · потрачено").font(.system(size: 14)).foregroundStyle(Theme.brandSoft)
            (Text(Money.number(report?.expense ?? 0)).font(.system(size: 30, weight: .bold))
             + Text(" из \(Money.format(report?.totalLimit ?? 0))").font(.system(size: 15)))
                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            ProgressBar(value: progress, color: .white, track: .white.opacity(0.25))
            HStack {
                Text("Исполнено \(Percent.format(report?.totalExecution))")
                Spacer()
                Text(viewModel.remaining >= 0
                     ? "Осталось \(Money.format(viewModel.remaining))"
                     : "Перерасход \(Money.format(-viewModel.remaining))")
            }
            .font(.system(size: 14)).foregroundStyle(Theme.brandSoft)
            if let forecast = viewModel.forecast {
                Text("Прогноз на месяц: \(Money.format(Money.whole(forecast)))")
                    .font(.system(size: 13)).foregroundStyle(.white.opacity(0.85))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Theme.brand, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
    }

    private var progress: Double {
        guard let report = viewModel.report, report.totalLimit > 0 else { return 0 }
        return NSDecimalNumber(decimal: report.expense / report.totalLimit).doubleValue
    }

    private var summaryGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
            ForEach(LimitStatus.summaryOrder, id: \.self) { status in
                HStack(spacing: 10) {
                    Text("\(viewModel.counts[status] ?? 0)").font(.system(size: 22, weight: .bold))
                    Text(status.title).font(.system(size: 13)).lineLimit(2)
                }
                .foregroundStyle(status.color)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(status.tint, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private var limitsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(viewModel.rows.enumerated()), id: \.element.id) { index, row in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.name).font(.system(size: 15, weight: .medium)).lineLimit(1)
                            Text(row.status.title).font(.system(size: 12, weight: .medium)).foregroundStyle(row.status.color)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(Percent.format(row.execution)).font(.system(size: 15, weight: .semibold)).monospacedDigit()
                            Text("\(Money.number(row.spent)) из \(Money.number(row.limit))")
                                .font(.system(size: 12)).foregroundStyle(Theme.secondary).monospacedDigit()
                        }
                    }
                    ProgressBar(value: ratio(row), color: row.status.color)
                }
                .padding(.vertical, 12)
                .overlay(alignment: .top) {
                    if index > 0 { Rectangle().fill(Theme.divider).frame(height: 1) }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(Theme.text)
        .card(padding: EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
    }

    private func ratio(_ row: BudgetViewModel.Row) -> Double {
        guard row.limit > 0 else { return 1 }
        return NSDecimalNumber(decimal: row.spent / row.limit).doubleValue
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Лимиты не заданы").font(.system(size: 16, weight: .semibold))
            Text("Задайте лимиты по категориям на месяц. Когда расходы подойдут к 80 % лимита, придет уведомление.")
                .font(.system(size: 14)).foregroundStyle(Theme.secondary)
            Button("Задать лимиты") { isEditing = true }.buttonStyle(.borderedProminent).tint(Theme.brand)
        }
        .foregroundStyle(Theme.text)
        .card()
    }

    private var ruleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Подсказка: правило 50/30/20", systemImage: "lightbulb").font(.system(size: 16, weight: .semibold))
            HStack(spacing: 8) {
                ForEach(viewModel.rule) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.group.title).font(.system(size: 13)).foregroundStyle(Theme.secondary)
                        Text(Percent.format(item.value)).font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(item.value == nil ? Theme.secondary : (item.isOK ? Theme.income : LimitStatus.warning.color))
                        Text(item.group == .savings ? "от 20 %" : (item.group == .needs ? "до 50 %" : "до 30 %"))
                            .font(.system(size: 12)).foregroundStyle(Theme.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Text(viewModel.advice).font(.system(size: 14)).foregroundStyle(Theme.secondary)
        }
        .foregroundStyle(Theme.text)
        .card()
    }
}
