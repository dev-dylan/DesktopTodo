import SwiftUI

struct TaskEditorView: View {
    let item: TodoItem
    @ObservedObject var store: TodoStore
    @State private var title: String
    @State private var quadrant: Quadrant
    @State private var hasDate: Bool
    @State private var date: Date
    @Environment(\.dismiss) private var dismiss

    init(item: TodoItem, store: TodoStore) {
        self.item = item
        self.store = store
        _title = State(initialValue: item.title)
        _quadrant = State(initialValue: item.quadrant)
        _hasDate = State(initialValue: item.scheduledDate != nil)
        _date = State(initialValue: item.scheduledDate ?? Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text("编辑任务")
                    .font(.system(size: 18, weight: .semibold))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .background(.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭任务编辑")
            }
            TaskEditFields(title: $title, quadrant: $quadrant, hasDate: $hasDate, date: $date,
                           onCancel: { dismiss() }, onSave: save)
        }
        .padding(24)
        .frame(width: 420)
        .modifier(TaskPopupSurface())
    }

    private func save() {
        let text = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        store.update(item, title: text, quadrant: quadrant, scheduledDate: hasDate ? date : nil)
        dismiss()
    }
}

struct TaskEditFields: View {
    @Binding var title: String
    @Binding var quadrant: Quadrant
    @Binding var hasDate: Bool
    @Binding var date: Date
    let onCancel: () -> Void
    let onSave: () -> Void
    @State private var showCalendar = false
    @FocusState private var isEditorFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("任务内容")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(TodoStyle.secondary)
            TextField("任务内容", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 15, weight: .medium))
                .focused($isEditorFocused)
                .padding(14)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(.white.opacity(isEditorFocused ? 0.26 : 0.10), lineWidth: 0.5)
                }
                .onSubmit { onSave() }
                .onAppear { isEditorFocused = true }
                .accessibilityLabel("编辑任务内容")
            HStack {
                Label("所属象限", systemImage: "square.grid.2x2")
                    .foregroundStyle(TodoStyle.secondary)
                Spacer()
                Picker("所属象限", selection: $quadrant) {
                    ForEach(Quadrant.allCases, id: \.self) { quadrant in
                        Text(quadrant.displayTitle).tag(quadrant)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }
            .font(.system(size: 12))
            VStack(spacing: 12) {
                HStack {
                    Label("安排时间", systemImage: "calendar.badge.clock")
                        .foregroundStyle(TodoStyle.secondary)
                    Spacer()
                    Toggle("安排时间", isOn: $hasDate)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
                .font(.system(size: 12))
                if hasDate {
                    HStack(spacing: 10) {
                        Button { showCalendar.toggle() } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "calendar")
                                Text(date, format: .dateTime.month().day().weekday(.wide).locale(Locale(identifier: "zh_CN")))
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                            }
                            .font(.system(size: 12))
                            .padding(14)
                            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("选择编辑任务日期")
                        .popover(isPresented: $showCalendar) {
                            VStack(spacing: 16) {
                                TaskMonthPicker(date: $date)
                                Button("完成") { showCalendar = false }
                                    .buttonStyle(TodoQuietButtonStyle())
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }
                            .padding(22)
                            .frame(width: 350)
                            .modifier(TaskPopupSurface())
                        }
                        TaskTimeField(date: $date)
                    }
                }
            }
            TaskPopupSeparator()
            HStack {
                Button("取消", action: onCancel)
                    .buttonStyle(TodoQuietButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("保存修改") { onSave() }
                    .buttonStyle(TaskPopupPrimaryStyle())
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
