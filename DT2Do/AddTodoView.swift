import SwiftUI

struct AddTodoView: View {
    @ObservedObject var store: TodoStore
    @State private var title = ""
    @State private var quadrant: Quadrant = .doFirst
    @State private var showManage = false
    @State private var showCalendar = false
    @State private var hasScheduledDate = true
    @State private var scheduledDate = Date()
    @FocusState private var isTitleFocused: Bool
    private let initialDate: Date?
    private let embedded: Bool
    private let onAdded: (() -> Void)?
    private let onCancel: (() -> Void)?

    init(store: TodoStore, initialQuadrant: Quadrant = .doFirst, initialDate: Date? = nil, embedded: Bool = false, onAdded: (() -> Void)? = nil, onCancel: (() -> Void)? = nil) {
        self.store = store
        self.initialDate = initialDate
        self.embedded = embedded
        self.onAdded = onAdded
        self.onCancel = onCancel
        _quadrant = State(initialValue: initialQuadrant)
        _scheduledDate = State(initialValue: TaskCalendar.defaultTaskDate(on: initialDate))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text("新建任务")
                    .font(.system(size: 18, weight: .semibold))
                Spacer()
                Button(action: { showManage = true }) {
                    Label("管理任务", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(TodoQuietButtonStyle())
                .popover(isPresented: $showManage) {
                    ManageView(store: store)
                }
                if let onCancel {
                    Button(action: onCancel) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 26, height: 26)
                            .background(.white.opacity(0.08), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭新建任务")
                }
            }

            TextField("任务内容", text: $title, prompt: Text("接下来要做什么？").foregroundStyle(TodoStyle.secondary.opacity(0.7)))
                .textFieldStyle(.plain)
                .font(.system(size: 16))
                .focused($isTitleFocused)
                .onSubmit(addTask)
                .padding(16)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(.white.opacity(isTitleFocused ? 0.26 : 0.10), lineWidth: 0.5)
                }
                .accessibilityLabel("任务内容")

            VStack(alignment: .leading, spacing: 10) {
                Text("所属象限")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(TodoStyle.secondary)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(Quadrant.allCases, id: \.self) { q in
                        Button(action: { quadrant = q }) {
                            HStack(alignment: .top, spacing: 9) {
                                Image(systemName: q.symbol)
                                    .font(.system(size: 14))
                                    .foregroundStyle(q.accentColor)
                                    .frame(width: 16, height: 17)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(q.displayTitle).font(.system(size: 12, weight: .medium))
                                    Text(q.subtitle)
                                        .font(.system(size: 10))
                                        .foregroundStyle(TodoStyle.secondary.opacity(0.8))
                                }
                                Spacer(minLength: 0)
                                if quadrant == q {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(TodoStyle.accent)
                                }
                            }
                        }
                        .buttonStyle(TaskPopupOptionStyle(isSelected: quadrant == q))
                        .accessibilityLabel(q.displayTitle)
                        .accessibilityValue(quadrant == q ? "已选中" : "未选中")
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("安排时间", systemImage: "calendar.badge.clock")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Toggle("安排时间", isOn: $hasScheduledDate)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
                if hasScheduledDate {
                    Button { showCalendar.toggle() } label: {
                        HStack {
                            Image(systemName: "calendar")
                                .foregroundStyle(TodoStyle.secondary)
                            Text(scheduledDate, format: .dateTime.month().day().weekday(.wide).locale(Locale(identifier: "zh_CN")))
                                .font(.system(size: 13, weight: .medium))
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(TodoStyle.secondary)
                        }
                        .padding(14)
                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("选择任务日期")
                    .accessibilityValue(scheduledDate.formatted(.dateTime.year().month().day()))
                    .popover(isPresented: $showCalendar) {
                        VStack(spacing: 16) {
                            TaskMonthPicker(date: $scheduledDate)
                            Button("完成") { showCalendar = false }
                                .buttonStyle(TodoQuietButtonStyle())
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .padding(22)
                        .frame(width: 350)
                        .modifier(TaskPopupSurface())
                    }
                    TaskTimeField(date: $scheduledDate)
                }
            }

            TaskPopupSeparator()
            HStack {
                Label("回车添加", systemImage: "return")
                    .font(.system(size: 11))
                    .foregroundStyle(TodoStyle.secondary.opacity(0.8))
                Spacer()
                Button(action: addTask) {
                    Label("添加任务", systemImage: "plus")
                }
                .buttonStyle(TaskPopupPrimaryStyle())
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 380)
        .modifier(TaskPopupSurface(isEnabled: !embedded))
        .onAppear {
            resetScheduledDate()
            // 等弹窗挂载到窗口后再获取输入焦点。
            DispatchQueue.main.async { isTitleFocused = true }
        }
    }

    private func addTask() {
        let text = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        store.add(title: text, quadrant: quadrant, scheduledDate: hasScheduledDate ? scheduledDate : nil)
        title = ""
        resetScheduledDate()
        isTitleFocused = true
        onAdded?()
    }

    private func resetScheduledDate() {
        hasScheduledDate = true
        scheduledDate = TaskCalendar.defaultTaskDate(on: initialDate)
    }
}
