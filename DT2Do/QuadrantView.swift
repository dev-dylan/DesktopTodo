import SwiftUI

private let todoDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "MM-dd HH:mm"
    return f
}()

struct QuadrantView: View {
    let quadrant: Quadrant
    @ObservedObject var store: TodoStore

    var items: [TodoItem] {
        let activeItems = store.items(for: quadrant).filter { !$0.isCompleted }
        return Array(activeItems.prefix(12))
    }

    var activeCount: Int {
        items.count
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                )
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(quadrant.tintGradient)
                )

            VStack(alignment: .leading, spacing: 8) {
                header

                if items.isEmpty {
                    Text("暂无待办")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                } else {
                    ForEach(items) { item in
                        TodoRowView(item: item, store: store)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(12)
        }
        .frame(minHeight: 250)
    }

    private var header: some View {
        HStack {
            HStack(spacing: 6) {
                Circle()
                    .fill(quadrant.accentColor)
                    .frame(width: 8, height: 8)
                Text(quadrant.title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }
            Spacer()
            Text("\(activeCount) 项")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }
}

struct TodoRowView: View {
    let item: TodoItem
    @ObservedObject var store: TodoStore

    var body: some View {
        HStack(spacing: 6) {
            Button(action: { store.toggle(item) }) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.5), lineWidth: 1)
                        .frame(width: 14, height: 14)
                    if item.isCompleted {
                        Circle()
                            .fill(Color.white.opacity(0.6))
                            .frame(width: 8, height: 8)
                    }
                }
            }
            .buttonStyle(.plain)

            Text(item.title)
                .font(.system(size: 12, design: .rounded))
                .foregroundColor(item.isCompleted ? .secondary : .primary)
                .strikethrough(item.isCompleted, color: .secondary)
                .lineLimit(1)

            Spacer()

            Text(todoDateFormatter.string(from: item.createdAt))
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundColor(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule().fill(Color.white.opacity(0.08))
                )
        }
    }
}
