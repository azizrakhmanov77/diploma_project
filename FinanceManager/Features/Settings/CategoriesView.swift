import SwiftData
import SwiftUI

/// Справочник категорий (ФТ-02): добавить, переименовать, скрыть. «Прочее» нельзя скрыть.
struct CategoriesView: View {
    let container: AppContainer
    let kind: CategoryKind
    @Query(sort: \Category.sortOrder) private var all: [Category]
    @State private var editing: Category?
    @State private var isAdding = false

    private var items: [Category] { all.filter { $0.kind == kind } }

    var body: some View {
        List {
            ForEach(items) { category in
                Button { editing = category } label: {
                    HStack(spacing: 12) {
                        CategoryIcon(symbol: category.icon, colorHex: category.colorHex, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(category.name).foregroundStyle(category.isHidden ? Theme.secondary : Theme.text)
                            if let group = category.needGroup {
                                Text(group.title).font(.caption).foregroundStyle(Theme.secondary)
                            }
                        }
                        Spacer()
                        if category.isHidden { Image(systemName: "eye.slash").foregroundStyle(Theme.secondary) }
                    }
                }
                .swipeActions {
                    if !category.isFallback {
                        Button(category.isHidden ? "Показать" : "Скрыть") { toggleHidden(category) }
                            .tint(category.isHidden ? Theme.brand : .gray)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(kind == .expense ? "Категории расходов" : "Категории доходов")
        .toolbar {
            Button("Добавить", systemImage: "plus") { isAdding = true }
        }
        .sheet(item: $editing) { CategoryEditView(container: container, kind: kind, category: $0) }
        .sheet(isPresented: $isAdding) { CategoryEditView(container: container, kind: kind, category: nil) }
    }

    private func toggleHidden(_ category: Category) {
        category.isHidden.toggle()
        try? container.modelContext.save()
        container.notifyChanged()
    }
}

struct CategoryEditView: View {
    @Environment(\.dismiss) private var dismiss
    let container: AppContainer
    let kind: CategoryKind
    let category: Category?

    @State private var name = ""
    @State private var group: NeedGroup = .wants
    @State private var icon = "tag.fill"
    @State private var color = "#3D4FC4"

    private let icons = ["tag.fill", "cart.fill", "house.fill", "car.fill", "fork.knife", "bag.fill", "cross.case.fill",
                         "book.fill", "gamecontroller.fill", "airplane", "pawprint.fill", "gift.fill", "wifi", "banknote.fill"]
    private let colors = ["#3D4FC4", "#7A47B8", "#8A6A0C", "#C0611A", "#23845A", "#B3261E", "#19A7B8", "#5B6070"]

    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("Название", text: $name) }
                if kind == .expense {
                    Section("Группа 50/30/20") {
                        Picker("Группа", selection: $group) {
                            ForEach(NeedGroup.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                Section("Значок") {
                    VStack(spacing: 10) {
                        ForEach([Array(icons.prefix(7)), Array(icons.dropFirst(7))], id: \.self) { row in
                            HStack(spacing: 8) {
                                ForEach(row, id: \.self) { symbol in
                                    CategoryIcon(symbol: symbol, colorHex: color, size: 36)
                                        .overlay(RoundedRectangle(cornerRadius: Theme.iconRadius)
                                            .stroke(symbol == icon ? Color(hex: color) : .clear, lineWidth: 2))
                                        .frame(maxWidth: .infinity)
                                        .onTapGesture { icon = symbol }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    HStack {
                        ForEach(colors, id: \.self) { hex in
                            Circle().fill(Color(hex: hex)).frame(width: 26, height: 26)
                                .overlay(Circle().stroke(.white, lineWidth: hex == color ? 3 : 0))
                                .shadow(radius: hex == color ? 2 : 0)
                                .onTapGesture { color = hex }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(category == nil ? "Новая категория" : "Категория")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                guard let category else { return }
                name = category.name
                group = category.needGroup ?? .wants
                icon = category.icon
                color = category.colorHex
            }
        }
    }

    private func save() {
        let title = name.trimmingCharacters(in: .whitespaces)
        if let category {
            category.name = title
            category.icon = icon
            category.colorHex = color
            if kind == .expense { category.needGroup = group }
        } else {
            let count = (try? container.modelContext.fetchCount(FetchDescriptor<Category>())) ?? 0
            container.modelContext.insert(Category(
                name: title, kind: kind, needGroup: kind == .expense ? group : nil,
                icon: icon, colorHex: color, sortOrder: count
            ))
        }
        try? container.modelContext.save()
        container.notifyChanged()
        dismiss()
    }
}

extension NeedGroup {
    var title: String {
        switch self {
        case .needs: "Обязательные"
        case .wants: "Желания"
        case .savings: "Сбережения"
        }
    }
}
