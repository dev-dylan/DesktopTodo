import Foundation
import Combine

class TodoStore: ObservableObject {
    @Published var items: [TodoItem] = []

    private let saveKey = "todo_items"
    private let kvStore = NSUbiquitousKeyValueStore.default

    init() {
        load()
        if items.isEmpty {
            insertSamples()
        }
        // 监听 iCloud 远端变更
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(iCloudDidChange),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: kvStore
        )
        kvStore.synchronize()
    }

    @objc private func iCloudDidChange(_ notification: Notification) {
        guard let keys = notification.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String],
              keys.contains(saveKey) else { return }
        DispatchQueue.main.async { self.load() }
    }

    func items(for quadrant: Quadrant) -> [TodoItem] {
        items.filter { $0.quadrant == quadrant }
            .sorted { $0.createdAt > $1.createdAt }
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

    func update(_ item: TodoItem, title: String) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].title = title
            save()
        }
    }

    func delete(_ item: TodoItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        kvStore.set(data, forKey: saveKey)
        kvStore.synchronize()
        // 本地也保留一份，离线时可用
        UserDefaults.standard.set(data, forKey: saveKey)
    }

    private func load() {
        // 优先读 iCloud，降级到本地
        let data = kvStore.data(forKey: saveKey)
            ?? UserDefaults.standard.data(forKey: saveKey)
        guard let data,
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
