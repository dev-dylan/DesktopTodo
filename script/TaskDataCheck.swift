import Foundation

// 所有读写落在内存与独立偏好域，绝不写真实 iCloud 或应用偏好。
final class MemoryCloudStore: NSUbiquitousKeyValueStore {
    var values: [String: Any] = [:]
    var writes = 0
    override func synchronize() -> Bool { true }
    override func data(forKey key: String) -> Data? { values[key] as? Data }
    override func set(_ anObject: Any?, forKey key: String) {
        values[key] = anObject
        writes += 1
    }
}

@main struct TaskDataCheck {
    static func main() throws {
        let legacy = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
        let items = try JSONDecoder().decode([TodoItem].self, from: legacy)
        precondition(!items.isEmpty && items.allSatisfy { $0.scheduledDate == nil })
        let roundtrip = try JSONEncoder().encode(items)
        let before = try JSONSerialization.jsonObject(with: legacy) as! NSArray
        let after = try JSONSerialization.jsonObject(with: roundtrip) as! NSArray
        precondition(before.isEqual(after), "增加可选日期不能改变旧字段或丢失任务")

        let domain = "DT2Do-layout-check-\(UUID().uuidString)"
        let preferences = UserDefaults(suiteName: domain)!
        defer { preferences.removePersistentDomain(forName: domain) }
        let cloud = MemoryCloudStore()
        cloud.values["todo_items"] = legacy
        let store = TodoStore(kvStore: cloud, preferences: preferences)
        precondition(store.items.count == items.count && cloud.writes == 0)
        precondition(store.panelLayout == .quadrants)
        for layout in PanelLayout.allCases {
            store.panelLayout = layout
            let restored = TodoStore(kvStore: cloud, preferences: preferences)
            precondition(restored.panelLayout == layout)
        }
        precondition(cloud.writes == 0, "切换展示方式不能重写任务")
        preferences.set("unknown-layout", forKey: PanelLayout.preferenceKey)
        precondition(TodoStore(kvStore: cloud, preferences: preferences).panelLayout == .quadrants)

        let date = Date(timeIntervalSinceReferenceDate: 815_398_765)
        precondition(TaskCalendar.defaultTaskDate(now: date) == date)
        let beforeAdd = Date()
        store.add(title: "默认当前时间", quadrant: .doFirst)
        let defaultTask = store.items.last!
        precondition(defaultTask.scheduledDate! >= beforeAdd && defaultTask.scheduledDate! <= Date())
        store.delete(defaultTask)
        store.add(title: "显式不安排日期", quadrant: .doFirst, scheduledDate: nil)
        precondition(store.items.last!.scheduledDate == nil)
        store.delete(store.items.last!)
        store.add(title: "日期回归任务", quadrant: .doFirst, scheduledDate: date)
        let task = store.items.last!
        precondition(task.scheduledDate == date, "保存任务不能丢失时分秒")
        let persisted = try JSONDecoder().decode([TodoItem].self, from: cloud.data(forKey: "todo_items")!)
        precondition(persisted.last!.scheduledDate == date)
        store.toggle(task)
        store.schedule(task, on: date.addingTimeInterval(172_800))
        let scheduled = store.items.last!
        precondition(scheduled.scheduledDate == date.addingTimeInterval(172_800))
        precondition(scheduled.id == task.id && scheduled.title == task.title && scheduled.createdAt == task.createdAt)
        precondition(scheduled.isCompleted && scheduled.quadrant == task.quadrant)
        store.update(scheduled, title: "更新后的任务", quadrant: .schedule, scheduledDate: scheduled.scheduledDate)
        precondition(store.items.last!.scheduledDate == scheduled.scheduledDate)
        let restoredTime = TodoStore(kvStore: cloud, preferences: preferences).items.last!.scheduledDate
        precondition(restoredTime == scheduled.scheduledDate)
        store.schedule(task, on: nil)
        precondition(store.items.last!.scheduledDate == nil && store.items.last!.isCompleted)
        let reloaded = TodoStore(kvStore: cloud, preferences: preferences)
        precondition(reloaded.items.last!.title == "更新后的任务" && reloaded.items.last!.scheduledDate == nil)
        store.delete(task)
        precondition(store.items.count == items.count)
        let untouched = try JSONEncoder().encode(store.items)
        let untouchedJSON = try JSONSerialization.jsonObject(with: untouched) as! NSArray
        precondition(before.isEqual(untouchedJSON))

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 6, hour: 14, minute: 35, second: 12))!
        let selectedDay = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20))!
        let selectedDate = TaskCalendar.defaultTaskDate(on: selectedDay, now: now, calendar: calendar)
        precondition(calendar.isDate(selectedDate, inSameDayAs: selectedDay))
        precondition(calendar.dateComponents([.hour, .minute, .second], from: selectedDate) == calendar.dateComponents([.hour, .minute, .second], from: now))
        for (year, month, count) in [(2024, 2, 29), (2021, 2, 28), (2026, 3, 31), (2026, 12, 31)] {
            let date = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
            let days = TaskCalendar.days(in: date, calendar: calendar)
            precondition(days.count == 42 && Set(days).count == 42)
            precondition(calendar.component(.weekday, from: days[0]) == 2)
            precondition(days.filter { calendar.isDate($0, equalTo: date, toGranularity: .month) }.count == count)
            for index in 1..<days.count {
                precondition(days[index] == calendar.date(byAdding: .day, value: 1, to: days[index - 1]))
                precondition(days[index] == calendar.startOfDay(for: days[index]))
            }
        }
        print("PASS: \(items.count) 条旧任务无损解码，默认当前时间、日历所选日期、时分秒保存和恢复、日期增改清除、展示偏好、月历闰年/跨年/夏令时")
    }
}
