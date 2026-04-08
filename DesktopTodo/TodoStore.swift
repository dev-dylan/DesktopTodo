import Foundation
import Combine
import Combine

class TodoStore: ObservableObject {
    @Published var items: [TodoItem] = []

    private let saveKey = "todo_items"

    init() {
        load()
        if items.isEmpty {
            insertSamples()
        }
    }

    func items(for quadrant: Quadrant) -> [TodoItem] {
        items.filter { $0.quadrant == quadrant }
    }

    func add(title: String, quadrant: Quadrant) {
        let item = TodoItem(title: title, quadrant: quadrant)
        items.append(item)
        save()
    }

    func toggle(_ item: TodoItem) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].isCompleted.toggle()
            save()
        }
    }

    func delete(_ item: TodoItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: saveKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let decoded = try? JSONDecoder().decode([TodoItem].self, from: data) else { return }
        items = decoded
    }

    private func insertSamples() {
        items = [
            TodoItem(title: "修复线上 Bug", quadrant: .doFirst),
            TodoItem(title: "回复重要邮件", quadrant: .doFirst),
            TodoItem(title: "阅读技术文档", quadrant: .schedule),
            TodoItem(title: "整理代码结构", quadrant: .schedule),
            TodoItem(title: "安排团队会议", quadrant: .delegate),
            TodoItem(title: "整理桌面文件", quadrant: .eliminate),
        ]
        save()
    }
}
