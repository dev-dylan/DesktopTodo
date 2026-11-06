import SwiftUI
import AppKit

enum TodoStyle {
    static let paper = adaptive(light: 0xFDFCF9, dark: 0x202328)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x292D33)
    static let ink = adaptive(light: 0x30362F, dark: 0xF0F1F3)
    static let secondary = adaptive(light: 0x697166, dark: 0xE2E4E7)
    static let separator = adaptive(light: 0xD6D6D6, dark: 0x8C8C8C)
    static let hover = adaptive(light: 0xF1F3EC, dark: 0x353B42)
    static let accent = adaptive(light: 0x536B4F, dark: 0xB9CBAA)
    static let buttonFill = Color(red: 0.325, green: 0.420, blue: 0.310)

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: Double((hex >> 16) & 0xFF) / 255,
                green: Double((hex >> 8) & 0xFF) / 255,
                blue: Double(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

extension Quadrant {
    var displayTitle: String {
        switch self {
        case .doFirst: return "立即行动"
        case .schedule: return "计划去做"
        case .delegate: return "交给他人"
        case .eliminate: return "暂且搁置"
        }
    }

    var subtitle: String {
        switch self {
        case .doFirst: return "重要 · 紧急"
        case .schedule: return "重要 · 不紧急"
        case .delegate: return "不重要 · 紧急"
        case .eliminate: return "不重要 · 不紧急"
        }
    }

    var symbol: String {
        switch self {
        case .doFirst: return "smallcircle.filled.circle"
        case .schedule: return "calendar"
        case .delegate: return "arrow.up.right"
        case .eliminate: return "tray"
        }
    }

    var accentColor: Color {
        switch self {
        case .doFirst: return TodoStyle.adaptive(light: 0xAD5C4E, dark: 0xE79D8E)
        case .schedule: return TodoStyle.adaptive(light: 0x5B739B, dark: 0x9FB6DC)
        case .delegate: return TodoStyle.adaptive(light: 0x967437, dark: 0xD0B378)
        case .eliminate: return TodoStyle.adaptive(light: 0x71776A, dark: 0xAAB49E)
        }
    }
}

struct CreationButtonVisibility: ViewModifier {
    let isVisible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .disabled(!isVisible)
            .accessibilityHidden(!isVisible)
            .animation(isVisible && !reduceMotion ? .easeOut(duration: 0.14) : nil, value: isVisible)
    }
}

struct TodoPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(TodoStyle.buttonFill, in: RoundedRectangle(cornerRadius: 7))
            .opacity(!isEnabled ? 0.45 : (configuration.isPressed ? 0.8 : 1))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct TodoQuietButtonStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12))
            .foregroundStyle(TodoStyle.secondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(isSelected || configuration.isPressed ? TodoStyle.hover : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
    }
}
