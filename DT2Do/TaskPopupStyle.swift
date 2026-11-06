import SwiftUI

struct TaskPopupSurface: ViewModifier {
    var isEnabled = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .foregroundStyle(TodoStyle.ink)
            .tint(TodoStyle.accent)
            .preferredColorScheme(.dark)
            .background {
                if isEnabled {
                    if reduceTransparency {
                        RoundedRectangle(cornerRadius: 24).fill(TodoStyle.paper)
                    } else {
                        RoundedRectangle(cornerRadius: 24)
                            .fill(TodoStyle.paper.opacity(0.72))
                            .glassEffect(.clear.tint(.black.opacity(0.10)), in: RoundedRectangle(cornerRadius: 24))
                    }
                }
            }
            .presentationBackground(.clear)
    }
}

struct TaskPopupSeparator: View {
    var body: some View {
        Rectangle().fill(.white.opacity(0.12)).frame(height: 0.5)
    }
}

struct TaskPopupOptionStyle: ButtonStyle {
    var isSelected = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(configuration.isPressed ? 0.16 : (isSelected ? 0.12 : 0.04)), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.white.opacity(isSelected ? 0.24 : 0.07), lineWidth: 0.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct TaskPopupPrimaryStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(TodoStyle.buttonFill, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct TaskTimeField: View {
    @Binding var date: Date

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "clock")
                .foregroundStyle(TodoStyle.secondary)
            Text("时间").font(.system(size: 12))
            Spacer()
            DatePicker("时间", selection: $date, displayedComponents: .hourAndMinute)
                .datePickerStyle(.field)
                .labelsHidden()
                .controlSize(.large)
                .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }
}
