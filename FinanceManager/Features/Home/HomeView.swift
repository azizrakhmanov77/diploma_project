import SwiftUI

/// Макет Main: «Обзор», карточка остатков, итоги месяца, бюджет месяца, последние операции, кнопка «+».
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    @State private var isAddPresented = false
    @State private var isAccountPresented = false
    @State private var launchMetric: Int?
    @Binding var selectedTab: AppTab
    private let container: AppContainer

    init(container: AppContainer, selectedTab: Binding<AppTab>) {
        self.container = container
        _selectedTab = selectedTab
        _viewModel = State(initialValue: HomeViewModel(container: container))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                balanceCard
                if viewModel.hasAccounts {
                    summaryCard
                    if let report = viewModel.report, report.totalLimit > 0 { budgetCard(report) }
                    recentCard
                } else {
                    firstAccountCard
                }
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 96)
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .bottomTrailing) {
            if viewModel.hasAccounts { addButton }
        }
        .sheet(isPresented: $isAddPresented) { AddOperationView(container: container) }
        .sheet(isPresented: $isAccountPresented) { AccountEditView(container: container) }
        .task(id: container.revision) { viewModel.load() }
        .onAppear {
            LaunchClock.markHomeShown()
            if LaunchClock.isMeasuring { launchMetric = LaunchClock.homeShownMs }
        }
    }

    private var header: some View {
        HStack {
            Text("Обзор").font(.system(size: 28, weight: .bold)).foregroundStyle(Theme.text)
                // Только при замере запуска (-measureLaunch): UI-тест читает здесь время до показа экрана.
                .accessibilityValue(launchMetric.map { "\($0)" } ?? "")
            Spacer()
            Menu {
                Button("Предыдущий месяц", systemImage: "chevron.left") { viewModel.showPreviousMonth() }
                Button("Следующий месяц", systemImage: "chevron.right") { viewModel.showNextMonth() }
                    .disabled(viewModel.isCurrentMonth)
            } label: {
                HStack(spacing: 6) {
                    Text(viewModel.month.start.monthYear)
                    Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(Theme.card, in: Capsule())
            }
        }
    }

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Всего на счетах").font(.system(size: 14)).foregroundStyle(Theme.heroSoft)
                (Text(Money.number(viewModel.totalBalance)).font(.system(size: 32, weight: .bold))
                 + Text(" \(Money.symbol(for: CurrencySetting.code))").font(.system(size: 18, weight: .medium)))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            if viewModel.hasAccounts {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(viewModel.accounts) { account in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(account.name).font(.system(size: 12)).foregroundStyle(Theme.heroSoft).lineLimit(1)
                            Text(account.currency == CurrencySetting.code ? Money.number(account.balance)
                                 : Money.format(account.balance, currency: account.currency))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Theme.hero, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
    }

    private var summaryCard: some View {
        let report = viewModel.report
        let monthName = viewModel.month.start.formatted(.dateTime.month(.wide).locale(appLocale)).capitalizedFirst
        return VStack(alignment: .leading, spacing: 14) {
            Text("\(monthName): итоги месяца").font(.system(size: 16, weight: .semibold))
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    metric("Доходы", Money.signed(report?.income ?? 0), color: Theme.income)
                    metric("Расходы", Money.signed(-(report?.expense ?? 0)))
                }
                GridRow {
                    metric("Сальдо", Money.signed(report?.saldo ?? 0))
                    metric("Норма сбережений", Percent.format(report?.savingsRate))
                }
            }
        }
        .foregroundStyle(Theme.text)
        .card()
    }

    private func metric(_ title: String, _ value: String, color: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 13)).foregroundStyle(Theme.secondary)
            Text(value).font(.system(size: 18, weight: .semibold)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.7).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func budgetCard(_ report: MonthReport) -> some View {
        Button { selectedTab = .budget } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Бюджет месяца").font(.system(size: 16, weight: .semibold))
                    Spacer()
                    Text(Percent.format(report.totalExecution)).font(.system(size: 14)).foregroundStyle(Theme.secondary)
                }
                ProgressBar(value: viewModel.budgetProgress)
                Text("Потрачено \(Money.number(report.expense)) из \(Money.format(report.totalLimit))")
                    .font(.system(size: 14)).foregroundStyle(Theme.secondary)
                if let alert = viewModel.budgetAlert {
                    Label(alert, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.warningText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 12)
                        .background(LimitStatus.warning.tint, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .foregroundStyle(Theme.text)
            .card()
        }
        .buttonStyle(.plain)
    }

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Последние операции").font(.system(size: 16, weight: .semibold))
                Spacer()
                Button("Все") { selectedTab = .operations }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.brand)
                    .padding(.vertical, 6)
            }
            .padding(.bottom, 6)
            if viewModel.recent.isEmpty {
                Text("В этом месяце операций нет").font(.system(size: 14)).foregroundStyle(Theme.secondary).padding(.vertical, 10)
            }
            ForEach(viewModel.recent) { OperationRow(model: $0) }
        }
        .foregroundStyle(Theme.text)
        .card(padding: EdgeInsets(top: 18, leading: 20, bottom: 8, trailing: 20))
    }

    private var firstAccountCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Начните с первого счета").font(.system(size: 16, weight: .semibold))
            Text("Добавьте карту, наличные или накопления. Остаток будет пересчитываться по операциям.")
                .font(.system(size: 14)).foregroundStyle(Theme.secondary)
            Button("Добавить счет") { isAccountPresented = true }
                .buttonStyle(.borderedProminent)
                .tint(Theme.brand)
        }
        .foregroundStyle(Theme.text)
        .card()
    }

    private var addButton: some View {
        Button { isAddPresented = true } label: {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(Theme.hero, in: Circle())
                .shadow(color: Theme.hero.opacity(0.35), radius: 10, y: 4)
        }
        .padding(.trailing, 20)
        .padding(.bottom, 16)
        .accessibilityLabel("Добавить операцию")
    }
}

/// Полоса прогресса высотой 10 pt, как в макетах «Главная» и «Бюджет».
struct ProgressBar: View {
    let value: Double
    var color: Color = Theme.brand
    var track: Color = Theme.track

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(color).frame(width: proxy.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 10)
        .accessibilityValue(Text("\(Int(value * 100)) процентов"))
    }
}
