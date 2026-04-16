import SwiftUI

struct AddTodoView: View {
    @ObservedObject var store: TodoStore
    @State private var title = ""
    @State private var quadrant: Quadrant = .doFirst
    @State private var showManage = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("添加任务")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(action: { showManage = true }) {
                    Label("管理", systemImage: "list.bullet")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
            }

            TextField("任务内容...", text: $title)
                .textFieldStyle(.roundedBorder)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(Quadrant.allCases, id: \.self) { q in
                    Button(action: { quadrant = q }) {
                        Text(q.title)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(quadrant == q ? q.accentColor.opacity(0.18) : Color.secondary.opacity(0.1))
                            .cornerRadius(6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(quadrant == q ? q.accentColor : Color.clear, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack {
                Spacer()
                Button("添加") {
                    let t = title.trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty else { return }
                    store.add(title: t, quadrant: quadrant)
                    title = ""
                }
                .keyboardShortcut(.return, modifiers: [])
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(16)
        .frame(width: 280)
        .sheet(isPresented: $showManage) {
            ManageView(store: store)
        }
    }
}

struct ManageView: View {
    @ObservedObject var store: TodoStore
    @State private var selectedQuadrant: Quadrant = .doFirst
    @State private var editingItemID: UUID? = nil
    @State private var editingText: String = ""
    @State private var editingQuadrant: Quadrant = .doFirst
    @Environment(\.dismiss) private var dismiss

    var items: [TodoItem] {
        store.items(for: selectedQuadrant).sorted { !$0.isCompleted && $1.isCompleted }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 顶部栏
            HStack {
                Text("任务管理")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button("完成") { dismiss() }
                    .buttonStyle(.plain)
                    .foregroundColor(.accentColor)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            // 象限选择
            HStack(spacing: 8) {
                ForEach(Quadrant.allCases, id: \.self) { q in
                    Button(action: { selectedQuadrant = q }) {
                        VStack(spacing: 2) {
                            Text(q.emoji)
                                .font(.system(size: 16))
                            Text(q.title)
                                .font(.system(size: 10))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(selectedQuadrant == q ? Color.accentColor.opacity(0.15) : Color.clear)
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(selectedQuadrant == q ? Color.accentColor : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider()

            // 任务列表
            if items.isEmpty {
                Spacer()
                Text("暂无任务")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                Spacer()
            } else {
                List {
                    ForEach(items) { item in
                        HStack(spacing: 10) {
                            Button(action: { store.toggle(item) }) {
                                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(item.isCompleted ? .accentColor : .secondary)
                                    .font(.system(size: 16))
                            }
                            .buttonStyle(.plain)

                            if editingItemID == item.id {
                                VStack(alignment: .leading, spacing: 8) {
                                    TextField("任务内容", text: $editingText, onCommit: {
                                        commitEdit(item: item)
                                    })
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 13))

                                    Picker("所属象限", selection: $editingQuadrant) {
                                        ForEach(Quadrant.allCases, id: \.self) { quadrant in
                                            Text(quadrant.title).tag(quadrant)
                                        }
                                    }
                                    .labelsHidden()
                                    .pickerStyle(.menu)
                                    .controlSize(.small)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                Text(item.title)
                                    .font(.system(size: 13))
                                    .foregroundColor(item.isCompleted ? .secondary : .primary)
                                    .strikethrough(item.isCompleted)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        guard !item.isCompleted else { return }
                                        startEditing(item)
                                    }
                            }

                            Spacer()

                            if editingItemID == item.id {
                                Button("保存") { commitEdit(item: item) }
                                    .buttonStyle(.plain)
                                    .foregroundColor(.accentColor)
                                    .font(.system(size: 12))
                            } else {
                                Button(action: { store.delete(item) }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listStyle(.plain)
            }
        }
        .frame(width: 360, height: 480)
    }

    private func commitEdit(item: TodoItem) {
        let t = editingText.trimmingCharacters(in: .whitespaces)
        if !t.isEmpty {
            store.update(item, title: t, quadrant: editingQuadrant)
        }
        editingItemID = nil
        editingText = ""
        editingQuadrant = .doFirst
    }

    private func startEditing(_ item: TodoItem) {
        editingItemID = item.id
        editingText = item.title
        editingQuadrant = item.quadrant
    }
}
