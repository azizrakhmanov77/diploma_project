import Charts
import SwiftUI

/// Макет Analytics: период (месяц, год, свои даты), переключатель «Расходы | Доходы», кольцевая диаграмма,
/// строки категорий, доходы и расходы по месяцам.
struct AnalyticsView: View {
    @State private var viewModel: AnalyticsViewModel
    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: AnalyticsViewModel(container: container))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Период", selection: $viewModel.scope) {
                    ForEach(AnalyticsPeriod.Scope.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("analyticsScope")
                header
                Picker("Показатель", selection: $viewModel.mode) {
                    ForEach(AnalyticsViewModel.Mode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                donutCard
                if !viewModel.slices.isEmpty { categoriesCard }
                historyCard
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .navigationTitle("Аналитика")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: container.revision) { viewModel.load() }
    }

    @ViewBuilder private var header: some View {
        if viewModel.canNavigate {
            HStack {
                Button { viewModel.showPrevious() } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel("Предыдущий период")
                Spacer()
                Text(viewModel.title).font(.system(size: 16, weight: .semibold))
                Spacer()
                Button { viewModel.showNext() } label: { Image(systemName: "chevron.right") }
                    .disabled(viewModel.isCurrentPeriod)
                    .accessibilityLabel("Следующий период")
            }
            .foregroundStyle(Theme.text)
        } else {
            VStack(spacing: 8) {
                DatePicker("С", selection: $viewModel.customFrom, in: ...viewModel.customTo, displayedComponents: .date)
                DatePicker("По", selection: $viewModel.customTo, in: viewModel.customFrom..., displayedComponents: .date)
            }
            .font(.system(size: 15))
            .foregroundStyle(Theme.text)
            .card(padding: EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
        }
    }

    private var donutCard: some View {
        VStack(spacing: 14) {
            Chart(viewModel.slices) { slice in
                SectorMark(angle: .value("Сумма", NSDecimalNumber(decimal: slice.amount).doubleValue),
                           innerRadius: .ratio(0.64), angularInset: 1.5)
                    .foregroundStyle(Color(hex: slice.colorHex))
                    .cornerRadius(3)
            }
            .chartBackground { _ in
                VStack(spacing: 2) {
                    Text(viewModel.mode == .expense ? "Расходы" : "Доходы")
                        .font(.system(size: 13)).foregroundStyle(Theme.secondary)
                    Text(Money.number(viewModel.total)).font(.system(size: 22, weight: .bold)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(Money.symbol(for: CurrencySetting.code)).font(.system(size: 13)).foregroundStyle(Theme.secondary)
                }
                .padding(.horizontal, 40)
            }
            .frame(height: 220)
            .overlay {
                if viewModel.slices.isEmpty {
                    Text("Нет данных за период").font(.system(size: 14)).foregroundStyle(Theme.secondary)
                }
            }
            .accessibilityLabel("Структура \(viewModel.mode == .expense ? "расходов" : "доходов") за \(viewModel.title)")

            Text(viewModel.compareText).font(.system(size: 14)).foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(Theme.text)
        .card()
    }

    private var categoriesCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(viewModel.slices.enumerated()), id: \.element.id) { index, slice in
                HStack(spacing: 10) {
                    Circle().fill(Color(hex: slice.colorHex)).frame(width: 10, height: 10)
                    Text(slice.name).font(.system(size: 15)).lineLimit(1)
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Money.number(slice.amount)).font(.system(size: 15, weight: .semibold)).monospacedDigit()
                        HStack(spacing: 6) {
                            Text(Percent.format(slice.share))
                            Text(Percent.signed(slice.dynamics))
                                .foregroundStyle(dynamicsColor(slice.dynamics))
                        }
                        .font(.system(size: 12)).foregroundStyle(Theme.secondary).monospacedDigit()
                    }
                }
                .padding(.vertical, 10)
                .overlay(alignment: .top) {
                    if index > 0 { Rectangle().fill(Theme.divider).frame(height: 1) }
                }
            }
            Text("Доля в \(viewModel.mode == .expense ? "расходах" : "доходах") периода и изменение к предыдущему периоду")
                .font(.system(size: 12)).foregroundStyle(Theme.secondary).padding(.top, 6)
        }
        .foregroundStyle(Theme.text)
        .card(padding: EdgeInsets(top: 8, leading: 20, bottom: 14, trailing: 20))
    }

    /// Для расходов рост – плохо (красный), для доходов – хорошо (зеленый).
    private func dynamicsColor(_ value: Decimal?) -> Color {
        guard let value, value != 0 else { return Theme.secondary }
        let good = viewModel.mode == .expense ? value < 0 : value > 0
        return good ? Theme.income : LimitStatus.exceeded.color
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(viewModel.scope == .month ? "Доходы и расходы за полгода" : "Доходы и расходы по месяцам")
                .font(.system(size: 16, weight: .semibold))
            Chart {
                ForEach(viewModel.history) { bar in
                    if bar.income > 0 {
                        BarMark(x: .value("Месяц", bar.month, unit: .month),
                                y: .value("Сумма", NSDecimalNumber(decimal: bar.income).doubleValue))
                            .foregroundStyle(by: .value("Тип", "Доходы"))
                            .position(by: .value("Тип", "Доходы"))
                    }
                    if bar.expense > 0 {
                        BarMark(x: .value("Месяц", bar.month, unit: .month),
                                y: .value("Сумма", NSDecimalNumber(decimal: bar.expense).doubleValue))
                            .foregroundStyle(by: .value("Тип", "Расходы"))
                            .position(by: .value("Тип", "Расходы"))
                    }
                }
            }
            .chartForegroundStyleScale(["Доходы": Theme.income, "Расходы": Theme.brand])
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let number = value.as(Double.self) { Text(Money.short(Decimal(number))) }
                    }
                }
            }
            .frame(height: 200)
            .accessibilityIdentifier("historyChart")
        }
        .foregroundStyle(Theme.text)
        .card()
    }
}
