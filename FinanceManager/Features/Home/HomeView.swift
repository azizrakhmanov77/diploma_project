import SwiftUI

struct HomeView: View {
    @State private var viewModel: HomeViewModel
    @State private var isAddPresented = false
    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: HomeViewModel(container: container))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    monthSwitcher
                    balanceCard
                    summaryGrid
                    if !viewModel.riskyLines.isEmpty { limitsCard }
                    accountsCard
                }
                .padding(16)
                .padding(.bottom, 96)
            }
            .background(Color.screenBackground)
            .navigationTitle("Главная")
            .overlay(alignment: .bottomTrailing) { addButton }
            .sheet(isPresented: $isAddPresented) {
                AddOperationView(container: container)
            }
            .task(id: container.revision) { viewModel.load() }
        }
    }

    private var monthSwitcher: some View {
        HStack {
            Button { viewModel.showPreviousMonth() } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text(viewModel.month.start.formatted(.dateTime.month(.wide).year()).capitalized)
                .font(.headline)
            Spacer()
            Button { viewModel.showNextMonth() } label: { Image(systemName: "chevron.right") }
        }
        .padding(.horizontal, 8)
    }

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Всего на счетах").font(.subheadline).foregroundStyle(.white.opacity(0.8))
            Text(Money.format(viewModel.totalBalance))
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let forecast = viewModel.forecastTotal {
                Label("Прогноз расходов: \(Money.short(forecast))",
                      systemImage: viewModel.forecastExceedsLimits ? "exclamationmark.triangle.fill" : "chart.line.uptrend.xyaxis")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.brand, in: RoundedRectangle(cornerRadius: 20))
    }

    /// Сетка 2×2: доходы, расходы, сальдо, норма сбережений.
    private var summaryGrid: some View {
        let report = viewModel.report
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            SummaryTile(title: "Доходы", value: Money.short(report?.income ?? 0), tint: .green)
            SummaryTile(title: "Расходы", value: Money.short(report?.expense ?? 0), tint: .red,
                        footnote: Percent.signed(report?.dynamics) + " к прошлому месяцу")
            SummaryTile(title: "Сальдо", value: Money.short(report?.saldo ?? 0), tint: .brand)
            SummaryTile(title: "Норма сбережений", value: Percent.format(report?.savingsRate), tint: .teal)
        }
    }

    private var limitsCard: some View {
        Card(title: "Лимиты под угрозой") {
            ForEach(viewModel.riskyLines) { line in
                HStack {
                    Text(viewModel.categoryNames[line.categoryID] ?? "Категория")
                    Spacer()
                    Text(Percent.format(line.execution)).monospacedDigit()
                    Circle().fill((line.status ?? .normal).color).frame(width: 10, height: 10)
                }
                .font(.subheadline)
            }
        }
    }

    private var accountsCard: some View {
        Card(title: "Счета") {
            if viewModel.accounts.isEmpty {
                Text("Добавьте счет в настройках").foregroundStyle(.secondary).font(.subheadline)
            }
            ForEach(viewModel.accounts) { account in
                HStack {
                    Image(systemName: account.icon).foregroundStyle(Color.brand).frame(width: 28)
                    Text(account.name)
                    Spacer()
                    Text(Money.format(account.balance)).monospacedDigit()
                }
                .font(.subheadline)
            }
        }
    }

    private var addButton: some View {
        Button { isAddPresented = true } label: {
            Image(systemName: "plus")
                .font(.title2.bold())
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(Color.brand, in: Circle())
                .shadow(radius: 6, y: 3)
        }
        .padding(20)
        .accessibilityLabel("Добавить операцию")
    }
}

struct SummaryTile: View {
    let title: String
    let value: String
    let tint: Color
    var footnote: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.bold()).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.7)
            if let footnote {
                Text(footnote).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .padding(12)
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
    }
}
