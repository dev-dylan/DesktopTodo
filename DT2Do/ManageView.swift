import SwiftUI

struct ManageView: View {
    @ObservedObject var store: TodoStore
    @State private var selectedQuadrant: Quadrant = .doFirst
    @State private var showCompleted = true
    @State private var editingItemID: UUID?
    @State private var editingText = ""
    @State private var editingQuadrant: Quadrant = .doFirst
    @State private var editingHasDate = false
    @State private var editingDate = Date()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var items: [TodoItem] { store.items(for: selectedQuadrant) }
    private var pending: [TodoItem] { items.filter { !$0.isCompleted } }
    private var completed: [TodoItem] { items.filter(\.isCompleted) }

    var body: some View {
        VStack(spacing: 0) {
            header
            quadrantPicker
            TaskPopupSeparator().padding(.horizontal, 24)
            if pending.isEmpty && (!showCompleted || completed.isEmpty) {
                emptyState
            } else {
                ScrollViewReader { scroll in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            if !pending.isEmpty {
                                sectionHeading("待办", count: pending.count)
                                ForEach(pending) { item in taskRow(item).id(item.id) }
                            }
                            if showCompleted && !completed.isEmpty {
                                sectionHeading("已完成", count: completed.count)
                                    .padding(.top, pending.isEmpty ? 0 : 14)
                                ForEach(completed) { item in taskRow(item).id(item.id) }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                    }
                    .onChange(of: editingItemID) { _, id in
                        if let id { scroll.scrollTo(id, anchor: .top) }
                    }
                }
            }
            TaskPopupSeparator().padding(.horizontal, 24)
            footer
        }
        .frame(width: 620, height: 680)
        .modifier(TaskPopupSurface())
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 6) {
                Text("任务管理")
                    .font(.system(size: 20, weight: .semibold))
                Text("\(store.items.filter { !$0.isCompleted }.count) 项待办 · \(store.items.filter(\.isCompleted).count) 项已完成")
                    .font(.system(size: 12))
                    .foregroundStyle(TodoStyle.secondary.opacity(0.85))
                    .monospacedDigit()
            }
            Spacer()
            Button { showCompleted.toggle() } label: {
                Label(showCompleted ? "隐藏已完成" : "显示已完成", systemImage: "checkmark.circle")
            }
            .buttonStyle(TodoQuietButtonStyle(isSelected: showCompleted))
            .accessibilityValue(showCompleted ? "已显示" : "已隐藏")
            Button("完成") { dismiss() }
                .buttonStyle(TaskPopupPrimaryStyle())
        }
        .padding(24)
        .padding(.bottom, 2)
    }

    private var quadrantPicker: some View {
        HStack(spacing: 6) {
            ForEach(Quadrant.allCases, id: \.self) { quadrant in
                let selected = selectedQuadrant == quadrant
                Button {
                    selectedQuadrant = quadrant
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: quadrant.symbol)
                            .foregroundStyle(quadrant.accentColor)
                        Text(quadrant.displayTitle)
                            .fontWeight(selected ? .semibold : .medium)
                        Text("\(store.items(for: quadrant).filter { !$0.isCompleted }.count)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(TodoStyle.secondary)
                            .monospacedDigit()
                    }
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(.white.opacity(selected ? 0.12 : 0), in: RoundedRectangle(cornerRadius: 11))
                    .contentShape(RoundedRectangle(cornerRadius: 11))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(quadrant.displayTitle)
                .accessibilityValue(selected ? "已选中" : "未选中")
            }
        }
        .padding(5)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 15))
        .padding(.horizontal, 24)
        .padding(.bottom, 18)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: selectedQuadrant)
    }

    private func sectionHeading(_ title: String, count: Int) -> some View {
        HStack(spacing: 8) {
            Text(title).fontWeight(.medium)
            Text("\(count)").monospacedDigit()
        }
        .font(.system(size: 11))
        .foregroundStyle(TodoStyle.secondary.opacity(0.8))
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    @ViewBuilder private func taskRow(_ item: TodoItem) -> some View {
        if editingItemID == item.id {
            editor(for: item)
        } else {
            ManagedTaskRow(item: item, onToggle: { store.toggle(item) }, onEdit: { startEditing(item) }, onDelete: { store.delete(item) })
        }
    }

    private func editor(for item: TodoItem) -> some View {
        TaskEditFields(title: $editingText, quadrant: $editingQuadrant, hasDate: $editingHasDate, date: $editingDate,
                       onCancel: cancelEdit, onSave: { commitEdit(item) })
        .padding(16)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
        }
        .padding(.vertical, 4)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: selectedQuadrant.symbol)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(selectedQuadrant.accentColor)
                .frame(width: 64, height: 64)
                .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20))
            Text(items.isEmpty ? "这个象限暂时没有任务" : "这个象限的待办已全部完成")
                .font(.system(size: 14, weight: .medium))
            Text(items.isEmpty ? "切换象限查看其他任务" : "点击「显示已完成」查看历史任务")
                .font(.system(size: 12))
                .foregroundStyle(TodoStyle.secondary.opacity(0.8))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        HStack {
            Circle().fill(selectedQuadrant.accentColor).frame(width: 5, height: 5)
            Text(selectedQuadrant.subtitle)
            Spacer()
            Text(editingItemID == nil ? "点击任务编辑" : "回车保存 · Esc 取消")
        }
        .font(.system(size: 11))
        .foregroundStyle(TodoStyle.secondary.opacity(0.8))
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
    }

    private func startEditing(_ item: TodoItem) {
        guard !item.isCompleted else { return }
        editingItemID = item.id
        editingText = item.title
        editingQuadrant = item.quadrant
        editingHasDate = item.scheduledDate != nil
        editingDate = item.scheduledDate ?? Date()
    }

    private func commitEdit(_ item: TodoItem) {
        let title = editingText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        store.update(item, title: title, quadrant: editingQuadrant, scheduledDate: editingHasDate ? editingDate : nil)
        cancelEdit()
    }

    private func cancelEdit() {
        editingItemID = nil
        editingText = ""
    }
}

private struct ManagedTaskRow: View {
    let item: TodoItem
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19, weight: .light))
                    .foregroundStyle(item.isCompleted ? TodoStyle.accent : TodoStyle.secondary.opacity(0.75))
                    .frame(width: 24, height: 28)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.isCompleted ? "恢复" : "完成")任务：\(item.title)")

            VStack(alignment: .leading, spacing: 6) {
                Text(item.title)
                    .font(.system(size: 14, weight: item.isCompleted ? .regular : .medium))
                    .foregroundStyle(item.isCompleted ? TodoStyle.secondary.opacity(0.75) : TodoStyle.ink)
                    .strikethrough(item.isCompleted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let date = item.scheduledDate {
                    Label(date.formatted(.dateTime.month().day().hour().minute().locale(Locale(identifier: "zh_CN"))), systemImage: "calendar")
                        .font(.system(size: 11))
                        .foregroundStyle(TodoStyle.secondary.opacity(0.8))
                }
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: onEdit)

            HStack(spacing: 2) {
                if !item.isCompleted {
                    Button(action: onEdit) { Image(systemName: "pencil").frame(width: 28, height: 28) }
                        .accessibilityLabel("编辑任务：\(item.title)")
                }
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash").frame(width: 28, height: 28)
                }
                .accessibilityLabel("删除任务：\(item.title)")
            }
            .font(.system(size: 12))
            .buttonStyle(.plain)
            .foregroundStyle(TodoStyle.secondary.opacity(isHovered ? 1 : 0.65))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.white.opacity(isHovered ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 12))
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
    }
}
