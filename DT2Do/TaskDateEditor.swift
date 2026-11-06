import SwiftUI

struct TaskDateEditor: View {
    let item: TodoItem
    @ObservedObject var store: TodoStore
    @State private var date: Date
    @Environment(\.dismiss) private var dismiss

    init(item: TodoItem, store: TodoStore) {
        self.item = item
        self.store = store
        _date = State(initialValue: item.scheduledDate ?? Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("安排日期").font(.system(size: 18, weight: .semibold))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .background(.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("取消安排日期")
            }
            HStack(alignment: .top, spacing: 10) {
                Circle().fill(item.quadrant.accentColor).frame(width: 6, height: 6).padding(.top, 6)
                Text(item.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(TodoStyle.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            TaskPopupSeparator()
            TaskMonthPicker(date: $date)
            TaskTimeField(date: $date)
            TaskPopupSeparator()
            HStack {
                if item.scheduledDate != nil {
                    Button("移除日期") {
                        store.schedule(item, on: nil)
                        dismiss()
                    }
                    .buttonStyle(TodoQuietButtonStyle())
                }
                Spacer()
                Button("保存") {
                    store.schedule(item, on: date)
                    dismiss()
                }
                .buttonStyle(TaskPopupPrimaryStyle())
                .keyboardShortcut(.return, modifiers: [])
            }
        }
        .padding(24)
        .frame(width: 360)
        .modifier(TaskPopupSurface())
    }
}
