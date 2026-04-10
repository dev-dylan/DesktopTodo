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
        store.items(for: quadrant).sorted { !$0.isCompleted && $1.isCompleted }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header
            HStack {
                Text(quadrant.emoji + " " + quadrant.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
                Spacer()
            }

            Divider().background(Color.white.opacity(0.2))

            // Items
            ForEach(items) { item in
                TodoRowView(item: item, store: store)
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(minHeight: 260)
        .background(quadrantBackground)
        .cornerRadius(10)
    }

    private var quadrantBackground: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(Color.white.opacity(0.07))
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
                .font(.system(size: 12))
                .foregroundColor(item.isCompleted ? .white.opacity(0.35) : .white.opacity(0.9))
                .strikethrough(item.isCompleted, color: .white.opacity(0.35))
                .lineLimit(1)

            Spacer()

            Text(todoDateFormatter.string(from: item.createdAt))
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.3))
                .lineLimit(1)

            Button(action: { store.delete(item) }) {
                Image(systemName: "xmark")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.3))
            }
            .buttonStyle(.plain)
            .opacity(item.isCompleted ? 1 : 0)
        }
    }
}
