import SwiftUI

private let headerDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.dateFormat = "M 月 d 日，EEEE"
    return formatter
}()

struct ContentView: View {
    @ObservedObject var store: TodoStore
    @ObservedObject var editingState: DesktopEditingState
    @Environment(\.displayScale) private var displayScale
    let shortcutAvailable: Bool
    let onFinishEditing: () -> Void
    private struct NewTask: Identifiable {
        let id = UUID()
        let quadrant: Quadrant
        let date: Date?
    }
    @State private var addingTask: NewTask?
    @State private var showManage = false
    @State private var showCompleted = false

    private var activeCount: Int { store.items.filter { !$0.isCompleted }.count }

    var body: some View {
        VStack(spacing: 0) {
            brandBar
                .shadow(color: .black.opacity(0.55), radius: 1.5, x: 0, y: 1)
            separator
            heading
                .shadow(color: .black.opacity(0.55), radius: 1.5, x: 0, y: 1)

            workspace
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            footer
        }
        .foregroundStyle(TodoStyle.ink)
        .preferredColorScheme(.dark)
        .tint(TodoStyle.accent)
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: editingState.isEditing ? 22 : 0, style: .continuous))
        .allowsHitTesting(editingState.isEditing)
        .onChange(of: editingState.isEditing) { _, isEditing in
            if !isEditing {
                addingTask = nil
                showManage = false
            }
        }
        // 由 SwiftUI 同时变换画面与命中区域，避免原生祖先缩放导致点击错位。
        .scaleEffect(editingState.scale)
    }

    @ViewBuilder private var workspace: some View {
        switch store.panelLayout {
        case .quadrants:
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    quadrant(.doFirst)
                    verticalSeparator
                    quadrant(.schedule)
                }
                separator.padding(.horizontal, 22)
                HStack(spacing: 0) {
                    quadrant(.delegate)
                    verticalSeparator
                    quadrant(.eliminate)
                }
            }
            .padding(.horizontal, 8)
        case .board:
            HStack(spacing: 0) {
                ForEach(Quadrant.allCases, id: \.self) { value in
                    if value != Quadrant.allCases.first { verticalSeparator }
                    quadrant(value, isBoard: true)
                }
            }
            .padding(.horizontal, 16)
        case .calendar:
            TaskCalendarView(store: store, isEditing: editingState.isEditing, showsCreationButtons: editingState.showsCreationButtons, showCompleted: showCompleted) { date in
                beginAdding(date: date)
            }
        }
    }

    private var brandBar: some View {
        HStack(spacing: 9) {
            Grid(horizontalSpacing: 3, verticalSpacing: 3) {
                GridRow { mark(); mark() }
                GridRow { mark(); mark().opacity(0.35) }
            }
            .rotationEffect(.degrees(-7))
            Text("DT2Do")
                .font(.system(size: 14, weight: .semibold))
                .tracking(-0.3)
            Spacer()
            if editingState.isEditing {
                Text("编辑模式")
                    .font(.system(size: 11))
                    .foregroundStyle(TodoStyle.secondary)
                Button(action: onFinishEditing) {
                    Text("完成编辑")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(TodoStyle.accent)
                        .padding(.vertical, 3)
                        .padding(.horizontal, 5)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            } else {
                Label("桌面\(store.panelLayout.title)", systemImage: store.panelLayout.symbol)
                    .font(.system(size: 11))
                    .foregroundStyle(TodoStyle.secondary)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 8)
    }

    private func mark() -> some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(TodoStyle.accent)
            .frame(width: 5, height: 5)
    }

    private var heading: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text("今天")
                    .font(.system(size: 28, weight: .semibold))
                    .tracking(-0.8)
                Text(headerDateFormatter.string(from: Date()))
                    .font(.system(size: 12))
                    .foregroundStyle(TodoStyle.secondary)
            }
            Spacer(minLength: 8)
            HStack(spacing: 5) {
                completedButton
                manageButton
                if editingState.isEditing {
                    newTodoButton
                        .modifier(CreationButtonVisibility(isVisible: editingState.showsCreationButtons))
                }
            }
        }
        .overlay {
            PanelLayoutPicker(store: store)
                .frame(width: 286)
        }
        .padding(.horizontal, 28)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var completedButton: some View {
        Button {
            showCompleted.toggle()
        } label: {
            Label(showCompleted ? "隐藏已完成" : "显示已完成", systemImage: "checkmark.circle")
        }
        .buttonStyle(TodoQuietButtonStyle(isSelected: showCompleted))
    }

    private var manageButton: some View {
        Button { showManage = true } label: {
            Label("管理任务", systemImage: "slider.horizontal.3")
        }
        .buttonStyle(TodoQuietButtonStyle())
        .popover(isPresented: $showManage) {
            ManageView(store: store)
        }
    }

    private var newTodoButton: some View {
        Button {
            beginAdding()
        } label: {
            Label("新建任务", systemImage: "plus")
        }
        .buttonStyle(TodoPrimaryButtonStyle())
        .popover(item: $addingTask) { task in
            AddTodoView(store: store, initialQuadrant: task.quadrant, initialDate: task.date)
        }
    }

    private func beginAdding(quadrant: Quadrant = .doFirst, date: Date? = nil) {
        addingTask = NewTask(quadrant: quadrant, date: date)
    }

    private func quadrant(_ quadrant: Quadrant, isBoard: Bool = false) -> some View {
        QuadrantView(
            quadrant: quadrant,
            store: store,
            isEditing: editingState.isEditing,
            showsCreationButtons: editingState.showsCreationButtons,
            showCompleted: showCompleted,
            isBoard: isBoard,
            onAdd: {
                beginAdding(quadrant: quadrant)
            }
        )
        .shadow(color: .black.opacity(0.55), radius: 1.5, x: 0, y: 1)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            separator
            HStack(spacing: 7) {
                Circle().fill(TodoStyle.accent).frame(width: 5, height: 5)
                Text("\(activeCount) 项待办")
                Text("·")
                Text("\(store.items.count - activeCount) 项已完成")
                Spacer(minLength: 10)
                Label("iCloud", systemImage: "icloud")
                    .padding(.leading, 8)
                editModeControl
            }
            .font(.system(size: 11))
            .foregroundStyle(TodoStyle.secondary)
            .padding(.vertical, 9)
            .shadow(color: .black.opacity(0.55), radius: 1.5, x: 0, y: 1)
        }
        .padding(.horizontal, 28)
    }

    private var editModeControl: some View {
        Group {
            if editingState.isEditing {
                Button(action: onFinishEditing) {
                    HStack(spacing: 10) {
                        Label("退出编辑", systemImage: "checkmark")
                        Text("Esc")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .opacity(0.8)
                    }
                }
                .buttonStyle(TaskPopupPrimaryStyle())
                .help("退出编辑并恢复桌面展示（Esc）")
            } else {
                HStack(spacing: 12) {
                    Label(shortcutAvailable ? "进入编辑" : "从菜单栏进入编辑", systemImage: "square.and.pencil")
                        .font(.system(size: 13, weight: .semibold))
                    if shortcutAvailable {
                        Text("⌥⌘E")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.2), lineWidth: 0.5)
                }
            }
        }
        .padding(.leading, 14)
    }

    private var separator: some View {
        Rectangle().fill(Color.white.opacity(0.25)).frame(height: 1 / displayScale)
    }

    private var verticalSeparator: some View {
        Rectangle().fill(Color.white.opacity(0.25)).frame(width: 1 / displayScale)
    }
}
