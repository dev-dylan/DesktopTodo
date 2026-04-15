import Foundation
import Combine

class TodoStore: ObservableObject {
    @Published var items: [TodoItem] = []

    private let saveKey = "todo_items"
    private let kvStore = NSUbiquitousKeyValueStore.default

    init() {
        // 先尝试从 iCloud 同步最新数据
        kvStore.synchronize()
        load()

        // 只在首次启动（本地和 iCloud 都没数据）时插入示例
        if items.isEmpty && !hasEverSaved() {
            insertSamples()
        }

        // 监听 iCloud 远端变更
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

    private func hasEverSaved() -> Bool {
        return kvStore.data(forKey: saveKey) != nil
            || UserDefaults.standard.data(forKey: saveKey) != nil
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        kvStore.set(data, forKey: saveKey)
        kvStore.synchronize()
        // 本地也保留一份，离线时可用
        UserDefaults.standard.set(data, forKey: saveKey)
    }

    private func decodeItems(from data: Data?) -> [TodoItem]? {
        guard let data else { return nil }
        return try? JSONDecoder().decode([TodoItem].self, from: data)
    }

    private func isSampleData(_ list: [TodoItem]) -> Bool {
        let sampleTitles: Set<String> = [
            "修复线上 Bug",
            "回复重要邮件",
            "阅读技术文档",
            "整理代码结构",
            "安排团队会议",
            "整理桌面文件",
        ]
        return list.count == 6 && Set(list.map(\.title)) == sampleTitles
    }

    private func load() {
        let iCloudItems = decodeItems(from: kvStore.data(forKey: saveKey))
        let localItems = decodeItems(from: UserDefaults.standard.data(forKey: saveKey))

        if let iCloudItems, let localItems {
            if isSampleData(iCloudItems) && !isSampleData(localItems) {
                items = localItems
                print("⚠️ TodoStore.load(): 检测到 iCloud 为示例数据，回退本地 \(localItems.count) 条")
                save() // 回写到 iCloud，修复脏数据
                return
            }

            items = iCloudItems
            print("✅ TodoStore.load(): 成功加载 iCloud \(iCloudItems.count) 条任务")
            return
        }

        if let iCloudItems {
            items = iCloudItems
            print("✅ TodoStore.load(): 成功加载 iCloud \(iCloudItems.count) 条任务")
            return
        }

        if let localItems {
            items = localItems
            print("✅ TodoStore.load(): 成功加载本地 \(localItems.count) 条任务")
            return
        }

        print("⚠️ TodoStore.load(): 没有找到任何数据")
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
