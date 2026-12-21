import SwiftUI

struct AddOperationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: AddOperationViewModel
    @FocusState private var amountFocused: Bool

    init(container: AppContainer, editing: FinanceTransaction? = nil) {
        _viewModel = State(initialValue: AddOperationViewModel(container: container, editing: editing))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Тип", selection: $viewModel.kind) {
                        ForEach(OperationKind.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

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

                if let error = viewModel.errorText {
                    Section { Text(error).foregroundStyle(.red) }
                }
            }
            .navigationTitle(viewModel.isEditing ? "Операция" : "Новая операция")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { if viewModel.save() { dismiss() } }
                        .disabled(!viewModel.canSave)
                }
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
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}
