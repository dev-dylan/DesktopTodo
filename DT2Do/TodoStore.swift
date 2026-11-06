import Foundation
import Combine

class TodoStore: ObservableObject {
    @Published var items: [TodoItem] = []
    @Published var panelLayout: PanelLayout {
        didSet { preferences.set(panelLayout.rawValue, forKey: PanelLayout.preferenceKey) }
    }

    private let saveKey = "todo_items"
    private let kvStore: NSUbiquitousKeyValueStore
    private let preferences: UserDefaults

    init(kvStore: NSUbiquitousKeyValueStore = .default, preferences: UserDefaults = .standard) {
        self.kvStore = kvStore
        self.preferences = preferences
        panelLayout = PanelLayout(rawValue: preferences.string(forKey: PanelLayout.preferenceKey) ?? "") ?? .quadrants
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

    func add(title: String, quadrant: Quadrant, scheduledDate: Date? = Date()) {
        let item = TodoItem(title: title, quadrant: quadrant, scheduledDate: scheduledDate)
        items.append(item)
        save()
    }

    func toggle(_ item: TodoItem) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].isCompleted.toggle()
            save()
        }
    }

    func update(_ item: TodoItem, title: String, quadrant: Quadrant? = nil, scheduledDate: Date?) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].title = title
            if let quadrant {
                items[idx].quadrant = quadrant
            }
            items[idx].scheduledDate = scheduledDate
            save()
        }
    }

    func schedule(_ item: TodoItem, on date: Date?) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].scheduledDate = date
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
