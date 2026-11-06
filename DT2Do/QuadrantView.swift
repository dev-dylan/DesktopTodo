import SwiftUI

private let todoDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter
}()

struct QuadrantView: View {
    let quadrant: Quadrant
    @ObservedObject var store: TodoStore
    var isEditing = false
    var showsCreationButtons = false
    var showCompleted = false
    var isBoard = false
    let onAdd: () -> Void

    private var activeItems: [TodoItem] {
        store.items(for: quadrant).filter { !$0.isCompleted }
    }

    private var items: [TodoItem] {
        activeItems + (showCompleted ? store.items(for: quadrant).filter(\.isCompleted) : [])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: quadrant.symbol)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(quadrant.accentColor)
                    .frame(width: 18)
                Text(quadrant.displayTitle)
                    .font(.system(size: 15, weight: .semibold))
                Text("\(activeItems.count)")
                    .font(.system(size: 12))
                    .foregroundStyle(TodoStyle.secondary)
                    .monospacedDigit()
            }
            Text(quadrant.subtitle)
                .font(.system(size: 11))
                .foregroundStyle(TodoStyle.secondary)
                .padding(.leading, 27)
                .padding(.top, 2)
                .padding(.bottom, 6)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: isBoard ? 8 : 2) {
                    if items.isEmpty {
                        Text("这里暂时没有待办")
                            .font(.system(size: 12))
                            .foregroundStyle(TodoStyle.secondary)
                            .padding(.leading, 27)
                            .padding(.top, 12)
                    } else {
                        ForEach(items) { item in
                            TodoRowView(item: item, store: store, isEditing: isEditing, isCard: isBoard)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            if isEditing {
                Button(action: onAdd) {
                    Label("添加任务", systemImage: "plus")
                        .font(.system(size: 12))
                        .foregroundStyle(TodoStyle.secondary)
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("在\(quadrant.displayTitle)添加任务")
                .padding(.leading, 27)
                .padding(.top, 3)
                .modifier(CreationButtonVisibility(isVisible: showsCreationButtons))
            }
        }
        .padding(.horizontal, isBoard ? 12 : 22)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct TodoRowView: View {
    let item: TodoItem
    @ObservedObject var store: TodoStore
    let isEditing: Bool
    var isCard = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    @State private var showDateEditor = false
    @State private var showTaskEditor = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if isEditing {
                Button(action: { store.toggle(item) }) {
                    completionIndicator
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(item.isCompleted ? "恢复任务" : "完成任务")：\(item.title)")
            } else {
                completionIndicator.padding(.vertical, 3)
            }

            if isEditing {
                Button { showTaskEditor = true } label: { taskDetails }
                    .buttonStyle(.plain)
                    .accessibilityLabel("编辑任务：\(item.title)")
                    .accessibilityHint("修改内容、象限、日期和时间")
            } else {
                taskDetails
            }
            if isEditing {
                Button { showDateEditor = true } label: {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 12))
                        .foregroundStyle(TodoStyle.secondary)
                        .frame(width: 20, height: 22)
                }
                .buttonStyle(.plain)
                .opacity(isHovered ? 1 : 0.4)
                .accessibilityLabel("安排日期：\(item.title)")
                .help("安排日期")
                .popover(isPresented: $showDateEditor) {
                    TaskDateEditor(item: item, store: store)
                }
            }
        }
        .padding(.vertical, isCard ? 10 : 4)
        .padding(.horizontal, isCard ? 10 : 6)
        .background(Color.white.opacity(isHovered && isEditing ? 0.10 : (isCard ? 0.04 : 0)), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.white.opacity(isHovered && isEditing ? 0.12 : (isCard ? 0.08 : 0)), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
        .onHover { isHovered = $0 }
        .help("\(item.title)\n创建于 \(todoDateFormatter.string(from: item.createdAt))")
        .popover(isPresented: $showTaskEditor) {
            TaskEditorView(item: item, store: store)
        }
        .onChange(of: isEditing) { _, editing in
            if !editing {
                showTaskEditor = false
                showDateEditor = false
            }
        }
        .contextMenu {
            if isEditing {
                Button("编辑任务", systemImage: "pencil") { showTaskEditor = true }
                Button("安排日期", systemImage: "calendar") { showDateEditor = true }
                if item.scheduledDate != nil {
                    Button("移除日期", systemImage: "calendar.badge.minus") { store.schedule(item, on: nil) }
                }
            }
        }
    }

    private var taskDetails: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(item.title)
                .font(.system(size: 14))
                .foregroundStyle(item.isCompleted ? TodoStyle.secondary : TodoStyle.ink)
                .strikethrough(item.isCompleted)
                .lineLimit(isCard ? 4 : 2)
                .fixedSize(horizontal: false, vertical: true)
            if let date = item.scheduledDate {
                Label {
                    Text(date, format: .dateTime.month().day().hour().minute())
                } icon: {
                    Image(systemName: "calendar")
                }
                .font(.system(size: 10))
                .foregroundStyle(TodoStyle.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var completionIndicator: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(item.isCompleted ? TodoStyle.buttonFill : .clear)
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(item.isCompleted ? TodoStyle.buttonFill : TodoStyle.secondary.opacity(0.75), lineWidth: 1)
            if item.isCompleted {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: 16, height: 16)
    }
}
