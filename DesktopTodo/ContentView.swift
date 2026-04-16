import SwiftUI

private let headerDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = .autoupdatingCurrent
    f.dateFormat = "M月d日 EEEE"
    return f
}()

struct ContentView: View {
    @ObservedObject var store: TodoStore

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                )
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.25),
                                    Color.white.opacity(0.05)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .blur(radius: 12)
                )

            VStack(spacing: 12) {
                header

                LazyVGrid(
                    columns: [GridItem(.flexible()), GridItem(.flexible())],
                    spacing: 10
                ) {
                    QuadrantView(quadrant: .doFirst, store: store)
                    QuadrantView(quadrant: .schedule, store: store)
                    QuadrantView(quadrant: .delegate, store: store)
                    QuadrantView(quadrant: .eliminate, store: store)
                }
            }
            .padding(16)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("四象限 Todo")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                Text(headerDateFormatter.string(from: Date()))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "pin.circle.fill")
                    .foregroundStyle(.secondary)
                Text("桌面贴")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
