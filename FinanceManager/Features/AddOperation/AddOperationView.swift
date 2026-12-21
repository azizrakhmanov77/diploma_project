import SwiftUI

struct AddOperationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: AddOperationViewModel
    @FocusState private var amountFocused: Bool
    @State private var confirmDelete = false

    init(container: AppContainer, editing: FinanceTransaction? = nil) {
        _viewModel = State(initialValue: AddOperationViewModel(container: container, editing: editing))
    }

    var body: some View {
        NavigationStack {
            Form {
                if !viewModel.templates.isEmpty {
                    Section("Шаблоны") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(viewModel.templates) { template in
                                    Button(template.title) { viewModel.apply(template) }
                                        .font(.system(size: 14, weight: .medium))
                                        .padding(.vertical, 8).padding(.horizontal, 12)
                                        .background(Theme.background, in: Capsule())
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                Section {
                    Picker("Тип", selection: $viewModel.kind) {
                        ForEach([OperationKind.expense, .income, .transfer], id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    Text("Сумма, \(Money.symbol(for: CurrencySetting.code))")
                        .font(.system(size: 13)).foregroundStyle(Theme.secondary)
                    TextField("0", text: $viewModel.amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 34, weight: .bold))
                        .focused($amountFocused)
                        .accessibilityLabel("Сумма")
                }

                Section {
                    Picker(viewModel.kind == .transfer ? "Со счета" : "Счет", selection: $viewModel.accountID) {
                        ForEach(viewModel.accounts) { Text($0.name).tag(Optional($0.id)) }
                    }
                    if viewModel.kind == .transfer {
                        Picker("На счет", selection: $viewModel.targetAccountID) {
                            Text("Не выбран").tag(UUID?.none)
                            ForEach(viewModel.accounts.filter { $0.id != viewModel.accountID }) {
                                Text($0.name).tag(Optional($0.id))
                            }
                        }
                    } else {
                        categoryGrid
                    }
                }

                Section {
                    DatePicker("Дата", selection: $viewModel.date, in: ...Date.now.addingTimeInterval(86_400 * 365))
                    TextField("Комментарий", text: $viewModel.note, axis: .vertical)
                }

                if let preview = viewModel.limitPreview {
                    Section {
                        Label(preview.text, systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(preview.status.color)
                            .listRowBackground(preview.status.tint)
                    }
                }

                if viewModel.isEditing {
                    Section {
                        Button("Удалить операцию", role: .destructive) { confirmDelete = true }
                    }
                } else if viewModel.kind != .transfer {
                    Section {
                        Toggle("Сохранить как шаблон", isOn: $viewModel.saveAsTemplate).tint(Theme.brand)
                        if viewModel.saveAsTemplate {
                            TextField("Название шаблона, например «Зарплата»", text: $viewModel.templateTitle)
                            Picker("Повторять", selection: $viewModel.recurrence) {
                                ForEach(RecurrenceRule.allCases, id: \.self) { Text($0.title).tag($0) }
                            }
                        }
                    } footer: {
                        if viewModel.saveAsTemplate && viewModel.recurrence != .none {
                            Text("Следующая операция будет создана автоматически при открытии приложения в день повтора.")
                        }
                    }
                }

                if let error = viewModel.errorText {
                    Section { Text(error).foregroundStyle(.red) }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button { if viewModel.save() { dismiss() } } label: {
                    Text("Сохранить").font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 16)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.brand)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .disabled(!viewModel.canSave)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
                .background(Theme.background)
            }
            .confirmationDialog("Удалить операцию?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Удалить", role: .destructive) { if viewModel.deleteEditing() { dismiss() } }
            }
            .navigationTitle(viewModel.isEditing ? "Операция" : "Новая операция")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            }
            .onAppear {
                viewModel.load()
                amountFocused = !viewModel.isEditing
            }
        }
    }

    private var categoryGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
            ForEach(viewModel.visibleCategories) { category in
                let selected = viewModel.categoryID == category.id
                Button { viewModel.categoryID = category.id } label: {
                    VStack(spacing: 4) {
                        Image(systemName: category.icon)
                            .font(.title3)
                            .foregroundStyle(selected ? .white : Color(hex: category.colorHex))
                            .frame(width: 48, height: 48)
                            .background(selected ? Color(hex: category.colorHex) : Color(hex: category.colorHex).opacity(0.12),
                                        in: Circle())
                        Text(category.name)
                            .font(.caption2)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.primary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(category.name)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}
