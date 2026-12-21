import SwiftUI

extension Color {
    /// Цвет из строки вида "#3D4FC4". При ошибке – серый.
    init(hex: String) {
        let digits = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else {
            self = .gray
            return
        }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

/// Цвета и размеры из макетов (холст «Дизайн приложения»).
enum Theme {
    static let brand = Color(hex: "#3D4FC4")
    static let brandSoft = Color(hex: "#DDE1FA")
    static let background = Color(hex: "#F4F5FA")
    static let card = Color.white
    static let text = Color(hex: "#14172B")
    static let secondary = Color(hex: "#5B6070")
    static let divider = Color(hex: "#EEF0F6")
    static let track = Color(hex: "#E6E8F2")
    static let border = Color(hex: "#D5D8E5")
    static let income = Color(hex: "#1F7A4F")
    static let warningText = Color(hex: "#8A4310")

    static let cardRadius: CGFloat = 20
    static let iconRadius: CGFloat = 12
    static let screenPadding: CGFloat = 20
}

extension LimitStatus {
    /// Цвет текста статуса (макет «Бюджет»).
    var color: Color {
        switch self {
        case .normal: Color(hex: "#1F7A4F")
        case .warning: Color(hex: "#9A4A10")
        case .exhausted: Color(hex: "#3D4FC4")
        case .exceeded: Color(hex: "#B3261E")
        }
    }

    /// Светлый фон плашки статуса.
    var tint: Color {
        switch self {
        case .normal: Color(hex: "#E3F4EB")
        case .warning: Color(hex: "#FDF0E6")
        case .exhausted: Color(hex: "#E9ECFB")
        case .exceeded: Color(hex: "#FBE9E7")
        }
    }
}

/// Карточка: белый фон, радиус 20, как во всех макетах.
struct CardBackground: ViewModifier {
    var padding = EdgeInsets(top: 18, leading: 20, bottom: 18, trailing: 20)
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
    }
}

extension View {
    func card(padding: EdgeInsets = EdgeInsets(top: 18, leading: 20, bottom: 18, trailing: 20)) -> some View {
        modifier(CardBackground(padding: padding))
    }
}

/// Иконка категории: цветной символ на светлой подложке 40×40.
struct CategoryIcon: View {
    let symbol: String
    let colorHex: String
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(Color(hex: colorHex))
            .frame(width: size, height: size)
            .background(Color(hex: colorHex).opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.iconRadius))
    }
}
