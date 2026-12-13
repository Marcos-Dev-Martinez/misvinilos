import SwiftUI
import UIKit

// Paleta "Jazz azul": blanco frío, azul marino y etiqueta azul intenso.
// Cada color tiene versión clara y oscura (modo oscuro del iPhone).
enum Tema {
    static let papel = Color(claro: 0xF4F6FB, oscuro: 0x0A1329)
    static let superficie = Color(claro: 0xFFFFFF, oscuro: 0x132046)
    static let tinta = Color(claro: 0x0D1A3A, oscuro: 0xEEF2FB)
    static let suave = Color(claro: 0x56607A, oscuro: 0x9EABC8)
    static let linea = Color(claro: 0x0D1A3A, oscuro: 0xEEF2FB, opacidad: 0.14)
    static let etiqueta = Color(claro: 0x1F4FD8, oscuro: 0x3D6CFF)
    static let peligro = Color(claro: 0xC02A1D, oscuro: 0xFF7A6B)

    /// Letra grande, estrecha y gruesa, como la de los carteles de conciertos.
    static func titular(_ tamano: CGFloat) -> Font {
        .system(size: tamano, weight: .black).width(.condensed)
    }
}

extension Color {
    /// Crea un color que cambia solo entre modo claro y oscuro.
    init(claro: UInt32, oscuro: UInt32, opacidad: CGFloat = 1) {
        self.init(uiColor: UIColor { rasgos in
            let hex = rasgos.userInterfaceStyle == .dark ? oscuro : claro
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: opacidad
            )
        })
    }
}

/// Convierte milisegundos en "3:45" o "1 h 12 min".
func formatoDuracion(_ milisegundos: Int) -> String {
    let s = milisegundos / 1000
    if s >= 3600 { return "\(s / 3600) h \((s % 3600) / 60) min" }
    return String(format: "%d:%02d", s / 60, s % 60)
}
