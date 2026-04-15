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
        let allItems = store.items(for: quadrant).sorted { !$0.isCompleted && $1.isCompleted }
        return Array(allItems.prefix(12))
    }

    var completedCount: Int {
        items.filter { $0.isCompleted }.count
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

                progressBar

                if items.isEmpty {
                    Text("暂无任务")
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
            Text("\(completedCount)/\(items.count)")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    private var progressBar: some View {
        GeometryReader { geo in
            let total = max(items.count, 1)
            let ratio = CGFloat(completedCount) / CGFloat(total)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 6)
                Capsule()
                    .fill(quadrant.accentColor.opacity(0.6))
                    .frame(width: geo.size.width * ratio, height: 6)
            }
        }
        .frame(height: 6)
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
