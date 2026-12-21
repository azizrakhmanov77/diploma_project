import SwiftUI

/// Макет Operations: поиск, чипсы типа, выбор счета, операции по дням с итогом дня.
struct OperationsView: View {
    @State private var viewModel: OperationsViewModel
    @State private var editing: FinanceTransaction?
    @State private var isAddPresented = false
    @State private var pendingDelete: UUID?
    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: OperationsViewModel(container: container))
    }

    var body: some View {
        List {
            Section {
                filters
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
            }

            if viewModel.days.isEmpty {
                ContentUnavailableView("Операций этого типа за период нет", systemImage: "tray")
                    .listRowBackground(Color.clear)
            }

            ForEach(viewModel.days) { day in
                Section {
                    ForEach(day.rows) { row in
                        Button { editing = viewModel.transaction(id: row.id) } label: {
                            OperationRow(model: row, showsDivider: false)
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("Удалить", role: .destructive) { pendingDelete = row.id }
                        }
                    }
                } header: {
                    HStack {
                        Text(dayTitle(day.day))
                        Spacer()
                        Text(Money.signed(day.total)).monospacedDigit()
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                    .textCase(nil)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Операции")
        .searchable(text: $viewModel.searchText, prompt: "Поиск по комментарию")
        .toolbar {
            Button("Добавить", systemImage: "plus") { isAddPresented = true }
                .disabled(viewModel.accounts.isEmpty)
        }
        .confirmationDialog("Удалить операцию?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                if let id = pendingDelete { viewModel.delete(id: id) }
                pendingDelete = nil
            }
        } message: {
            Text("Остатки счетов и бюджет будут пересчитаны.")
        }
        .sheet(item: $editing) { AddOperationView(container: container, editing: $0) }
        .sheet(isPresented: $isAddPresented) { AddOperationView(container: container) }
        .task(id: container.revision) { viewModel.load() }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(OperationFilter.allCases) { item in
                    let on = viewModel.filter == item
                    Button(item.title) { viewModel.filter = item }
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(on ? .white : Theme.text)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 14)
                        .background(on ? Theme.brand : Theme.card, in: Capsule())
                        .overlay(Capsule().stroke(on ? Theme.brand : Theme.border))
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
                filterMenu(viewModel.period.title) {
                    ForEach(OperationPeriod.allCases) { period in
                        Button(period.title) { viewModel.period = period }
                    }
                }
                filterMenu(viewModel.categoryTitle) {
                    Button("Все категории") { viewModel.categoryID = nil }
                    ForEach(viewModel.categories.filter { !$0.isHidden }) { category in
                        Button(category.name) { viewModel.categoryID = category.id }
                    }
                }
                Menu {
                    Button("Все счета") { viewModel.accountID = nil }
                    ForEach(viewModel.accounts) { account in
                        Button(account.name) { viewModel.accountID = account.id }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(viewModel.accountTitle)
                        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                    }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 14)
                    .background(Theme.card, in: Capsule())
                    .overlay(Capsule().stroke(Theme.border))
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func filterMenu<Items: View>(_ title: String, @ViewBuilder items: () -> Items) -> some View {
        Menu {
            items()
        } label: {
            HStack(spacing: 4) {
                Text(title).lineLimit(1)
                Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.text)
            .padding(.vertical, 8)
            .padding(.horizontal, 14)
            .background(Theme.card, in: Capsule())
            .overlay(Capsule().stroke(Theme.border))
        }
    }

    private func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Сегодня, \(day.dayMonth)" }
        if calendar.isDateInYesterday(day) { return "Вчера, \(day.dayMonth)" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(appLocale)).capitalizedFirst
    }
}
