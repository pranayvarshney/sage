import SwiftUI

public enum Theme {
    // Warm-minimalist dark-themed colors matching the Dribbble design language
    public static let background = Color(hex: "0B0C0E") // Deep matte charcoal
    public static let surface = Color(hex: "121517") // Warm matte card background
    public static let surfaceSecondary = Color(hex: "1B1E21") // Slightly lighter dark container
    
    // Core Dribbble palette accent colors
    public static let accentCyan = Color(hex: "A6D2C4") // Pastel Sage Green
    public static let primaryGlow = Color(hex: "E9C4BC") // Pastel Peach / Pink
    public static let successEmerald = Color(hex: "EAD5A0") // Pastel Yellow / Gold
    
    public static let textPrimary = Color(hex: "FFFFFF")
    public static let textSecondary = Color(hex: "7E868C") // Elegant low-contrast slate text
    
    // Dribbble-inspired solid gradients
    public static let mainGradient = LinearGradient(
        colors: [Color(hex: "A6D2C4"), Color(hex: "E9C4BC")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    public static let cardGradient = LinearGradient(
        colors: [Color(hex: "121517"), Color(hex: "15181B")],
        startPoint: .top,
        endPoint: .bottom
    )
    
    public static let successGradient = LinearGradient(
        colors: [Color(hex: "A6D2C4"), Color(hex: "EAD5A0")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    public static let investmentGradient = LinearGradient(
        colors: [Color(hex: "E9C4BC"), Color(hex: "EAD5A0")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    // Modern Warm-minimalist Card Modifier (Dribbble card style with high cornerRadius)
    public struct GlassCard: ViewModifier {
        public func body(content: Content) -> some View {
            content
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(cardGradient)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.white.opacity(0.04), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.3), radius: 10, x: 0, y: 8)
        }
    }
}

// SwiftUI Color extension to easily create HSL/Hex colors
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 1)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

extension View {
    public func glassCardStyle() -> some View {
        self.modifier(Theme.GlassCard())
    }
}
