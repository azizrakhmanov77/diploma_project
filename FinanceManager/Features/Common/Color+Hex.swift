import SwiftUI
import UIKit

extension Color {
    /// Цвет из строки вида "#3D4FC4". При ошибке – серый.
    init(hex: String) {
        self.init(uiColor: UIColor(hex: hex))
    }

    /// Цвет, который сам меняется со светлой темы на темную (НФТ-02).
    init(light: String, dark: String) {
        let lightColor = UIColor(hex: light), darkColor = UIColor(hex: dark)
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? darkColor : lightColor })
    }
}

extension UIColor {
    convenience init(hex: String) {
        let digits = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else {
            self.init(white: 0.5, alpha: 1)
            return
        }
        self.init(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }
}

/// Оформление, которое выбирает пользователь в настройках: как в системе, светлое или темное.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    static let key = "appearance"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "Как в системе"
        case .light: "Светлое"
        case .dark: "Темное"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Цвета и размеры из макетов (холст «Дизайн приложения»).
/// Светлые значения взяты из макетов, темные подобраны с тем же контрастом текста (не ниже 4,5 : 1).
enum Theme {
    static let brand = Color(light: "#3D4FC4", dark: "#7F8CF5")
    static let brandSoft = Color(light: "#DDE1FA", dark: "#262C55")
    static let background = Color(light: "#F4F5FA", dark: "#0E1016")
    static let card = Color(light: "#FFFFFF", dark: "#1B1E27")
    static let text = Color(light: "#14172B", dark: "#ECEEF5")
    static let secondary = Color(light: "#5B6070", dark: "#A5AABA")
    static let divider = Color(light: "#EEF0F6", dark: "#2A2E3A")
    static let track = Color(light: "#E6E8F2", dark: "#2E3241")
    static let border = Color(light: "#D5D8E5", dark: "#3A3F50")
    static let income = Color(light: "#1F7A4F", dark: "#5DD39E")
    static let warningText = Color(light: "#8A4310", dark: "#F2A65A")
    /// Фон карточки остатков и кнопки «+»: на нем всегда белый текст.
    static let hero = Color(hex: "#3D4FC4")
    static let heroSoft = Color(hex: "#DDE1FA")

    static let cardRadius: CGFloat = 20
    static let iconRadius: CGFloat = 12
    static let screenPadding: CGFloat = 20
}

extension LimitStatus {
    /// Цвет текста статуса (макет «Бюджет»).
    var color: Color {
        switch self {
        case .normal: Color(light: "#1F7A4F", dark: "#5DD39E")
        case .warning: Color(light: "#9A4A10", dark: "#F2A65A")
        case .exhausted: Color(light: "#3D4FC4", dark: "#8B97F5")
        case .exceeded: Color(light: "#B3261E", dark: "#FF7B72")
        }
    }

    /// Светлый фон плашки статуса.
    var tint: Color {
        switch self {
        case .normal: Color(light: "#E3F4EB", dark: "#163528")
        case .warning: Color(light: "#FDF0E6", dark: "#3A2716")
        case .exhausted: Color(light: "#E9ECFB", dark: "#232A52")
        case .exceeded: Color(light: "#FBE9E7", dark: "#3D1D1B")
        }
    }
}

/// Карточка: белый (в темной теме – темно-серый) фон, радиус 20, как во всех макетах.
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
