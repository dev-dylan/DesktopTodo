import Foundation
import Combine

class TodoStore: ObservableObject {
    @Published var items: [TodoItem] = []

    private let saveKey = "todo_items"
    private let kvStore = NSUbiquitousKeyValueStore.default
    private let importedSeedTasks: [(title: String, quadrant: Quadrant, isCompleted: Bool)] = [
        ("可以修改任务的象限", .schedule, false),
        ("统计 S 系列产品的续航时间", .schedule, false),
        ("S6 日语文案适配", .schedule, false),
        ("S6 实时转写结果展示", .schedule, false),
        ("S6 忘记密码功能兜底", .schedule, false),
        ("S6 需要适配 AI 总结，调用豆包模型", .schedule, false),
        ("做一个快速查看 sbe 或者 opus 时长的工具", .schedule, true),
        ("S6 转写切换 1.5B 大模型", .schedule, true),
        ("添加过的任务支持修改内容", .schedule, true),
        ("任务拖拽按照新到旧排序", .schedule, true),
        ("S6 相同音频，不同模型转写能力对比", .schedule, false),
        ("S6 海外版 OAT 现网回归", .schedule, false),
        ("不同型号转写模型版本", .schedule, false),
        ("研究院个人词库版本跟踪（谢云飞）", .schedule, false),
        ("S6 说明书添加引导文本，UI 中添加展示", .schedule, false),
        ("确认 S 系列需求排期和内容", .schedule, false),
        ("评估贴纸和修改说明书哪个成本高？快速决策", .schedule, true),
        ("确认国内版本转写模型和日本转写模型是什么", .schedule, true),
        ("统计 S 系列产品的续航时间", .schedule, true),
    ]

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

    private func cacheLocalCopy(_ items: [TodoItem]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: saveKey)
    }

    private func decodeItems(from data: Data?) -> [TodoItem]? {
        guard let data else { return nil }
        return try? JSONDecoder().decode([TodoItem].self, from: data)
    }

    private func makeImportedSeedItems() -> [TodoItem] {
        let baseDate = Date()
        let total = importedSeedTasks.count

        return importedSeedTasks.enumerated().map { index, task in
            TodoItem(
                title: task.title,
                quadrant: task.quadrant,
                isCompleted: task.isCompleted,
                createdAt: baseDate.addingTimeInterval(TimeInterval(total - index))
            )
        }
    }

    private func replaceWithImportedSeedItems() {
        items = makeImportedSeedItems()
        save()
    }

    private func load() {
        let iCloudItems = decodeItems(from: kvStore.data(forKey: saveKey))
        let localItems = decodeItems(from: UserDefaults.standard.data(forKey: saveKey))

        if let iCloudItems, let localItems {
            items = iCloudItems
            cacheLocalCopy(iCloudItems)
            print("✅ TodoStore.load(): 成功加载 iCloud \(iCloudItems.count) 条任务")
            return
        }

        if let iCloudItems {
            items = iCloudItems
            cacheLocalCopy(iCloudItems)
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
        replaceWithImportedSeedItems()
    }
}
