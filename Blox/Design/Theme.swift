import SwiftUI
import UIKit

enum RobloxColor {
    static let background = adaptive(light: 0xF7F7F8, dark: 0x0B0B0C)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x171719)
    static let elevated = adaptive(light: 0xFFFFFF, dark: 0x202024)
    static let field = adaptive(light: 0xF1F1F3, dark: 0x252529)
    static let fieldStrong = adaptive(light: 0xE8E8EC, dark: 0x2E2E33)
    static let text = adaptive(light: 0x101012, dark: 0xF6F6F8)
    static let secondaryText = adaptive(light: 0x6C6C72, dark: 0xA5A5AE)
    static let tertiaryText = adaptive(light: 0x95959C, dark: 0x777780)
    static let border = adaptive(light: 0xE7E7EB, dark: 0x2D2D32)
    static let borderStrong = adaptive(light: 0xD6D6DC, dark: 0x3A3A41)
    static let scrim = Color.black.opacity(0.35)

    static let black = Color(hex: 0x101012)
    static let white = Color.white
    static let robux = Color(hex: 0x00A86B)
    static let robuxSoft = Color(hex: 0xE6F7EF)
    static let blue = Color(hex: 0x00A2FF)
    static let blueSoft = Color(hex: 0xE6F6FF)
    static let red = Color(hex: 0xFF4B4B)
    static let redSoft = Color(hex: 0xFFECEC)
    static let orange = Color(hex: 0xFF9F0A)
    static let orangeSoft = Color(hex: 0xFFF3E0)
    static let green = Color(hex: 0x2ECC71)
    static let greenSoft = Color(hex: 0xE8F8EF)
    static let plus = Color(hex: 0xF5B400)
    static let verified = Color(hex: 0x00A2FF)
    static let purple = Color(hex: 0x8B5CF6)
    static let pink = Color(hex: 0xFF5A8A)

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(
            uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(hex: dark)
                    : UIColor(hex: light)
            }
        )
    }

    static func forHex(_ hex: String, fallback: Color = .gray) -> Color {
        guard let value = UInt32(hex.replacingOccurrences(of: "#", with: ""), radix: 16) else {
            return fallback
        }
        return Color(hex: value)
    }
}

enum RobloxFont {
    static func regular(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("BuilderSans-Regular", size: size, relativeTo: style)
    }

    static func medium(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("BuilderSans-Medium", size: size, relativeTo: style)
    }

    static func bold(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("BuilderSans-Bold", size: size, relativeTo: style)
    }

    static func extraBold(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("BuilderSans-ExtraBold", size: size, relativeTo: style)
    }

    static func icon(_ size: CGFloat) -> Font {
        .custom("BuilderIcons-Regular", size: size)
    }

    static func iconFilled(_ size: CGFloat) -> Font {
        .custom("BuilderIcons-Filled", size: size)
    }
}

enum Spacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    static let xxxl: CGFloat = 44
}

enum Radius {
    static let sm: CGFloat = 10
    static let md: CGFloat = 14
    static let lg: CGFloat = 18
    static let xl: CGFloat = 24
    static let pill: CGFloat = 999
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255
        let green = CGFloat((hex >> 8) & 0xFF) / 255
        let blue = CGFloat(hex & 0xFF) / 255
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}

extension View {
    func robloxCard(
        padding: CGFloat = Spacing.md,
        radius: CGFloat = Radius.lg,
        background: Color = RobloxColor.surface
    ) -> some View {
        self
            .padding(padding)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )
    }

    func robloxShadow() -> some View {
        shadow(color: Color.black.opacity(0.06), radius: 18, x: 0, y: 8)
    }

    func hideKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct PrimaryPillButtonStyle: ButtonStyle {
    var background: Color = RobloxColor.black
    var foreground: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(RobloxFont.bold(15))
            .foregroundStyle(foreground)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(background)
            .clipShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SecondaryPillButtonStyle: ButtonStyle {
    var background: Color = RobloxColor.field

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(RobloxFont.bold(15))
            .foregroundStyle(RobloxColor.text)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(background)
            .clipShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SurfaceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}
