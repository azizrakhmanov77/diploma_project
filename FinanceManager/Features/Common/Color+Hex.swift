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

    static let brand = Color(hex: "#3D4FC4")
    static let screenBackground = Color(hex: "#F4F5FA")
}

extension LimitStatus {
    var color: Color {
        switch self {
        case .normal: Color(hex: "#2E9E6A")
        case .warning: Color(hex: "#F08A24")
        case .exhausted: Color(hex: "#D9822B")
        case .exceeded: Color(hex: "#E0565B")
        }
    }
}
