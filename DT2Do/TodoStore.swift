import Foundation
import Combine

class TodoStore: ObservableObject {
    @Published var items: [TodoItem] = []

    private let saveKey = "todo_items"
    private let kvStore = NSUbiquitousKeyValueStore.default

    init() {
        kvStore.synchronize()
        load()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(iCloudDidChange),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: kvStore
        )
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

    func update(_ item: TodoItem, title: String, quadrant: Quadrant? = nil) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].title = title
            if let quadrant {
                items[idx].quadrant = quadrant
            }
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
    }

    private func decodeItems(from data: Data?) -> [TodoItem]? {
        guard let data else { return nil }
        return try? JSONDecoder().decode([TodoItem].self, from: data)
    }

    private func load() {
        let iCloudItems = decodeItems(from: kvStore.data(forKey: saveKey))

        if let iCloudItems {
            items = iCloudItems
            print("✅ TodoStore.load(): 成功加载 iCloud \(iCloudItems.count) 条任务")
            return
        }

        items = []
        print("⚠️ TodoStore.load(): 没有找到任何数据")
    }
}
