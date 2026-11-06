import Foundation

enum PanelLayout: String, CaseIterable, Identifiable {
    case quadrants
    case board
    case calendar

    static let preferenceKey = "panel_layout"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .quadrants: return "四象限"
        case .board: return "看板"
        case .calendar: return "日历"
        }
    }

    var symbol: String {
        switch self {
        case .quadrants: return "square.grid.2x2"
        case .board: return "rectangle.split.3x1"
        case .calendar: return "calendar"
        }
    }
}

enum Quadrant: String, CaseIterable, Codable {
    case doFirst = "doFirst"
    case schedule = "schedule"
    case delegate = "delegate"
    case eliminate = "eliminate"

    var title: String {
        switch self {
        case .doFirst: return "立即做"
        case .schedule: return "计划做"
        case .delegate: return "委托做"
        case .eliminate: return "搁置"
        }
    }

    var emoji: String {
        switch self {
        case .doFirst: return "🔴"
        case .schedule: return "🟡"
        case .delegate: return "🟠"
        case .eliminate: return "⚪"
        }
    }
}

struct TodoItem: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var quadrant: Quadrant
    var isCompleted: Bool = false
    var createdAt: Date = Date()
    var scheduledDate: Date? = nil
}

enum TaskCalendar {
    static func defaultTaskDate(on day: Date? = nil, now: Date = Date(), calendar: Calendar = .current) -> Date {
        guard let day else { return now }
        return calendar.date(
            bySettingHour: calendar.component(.hour, from: now),
            minute: calendar.component(.minute, from: now),
            second: calendar.component(.second, from: now),
            of: day
        ) ?? day
    }

    static func days(in month: Date, calendar: Calendar = .current) -> [Date] {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start else { return [] }
        let offset = (calendar.component(.weekday, from: start) + 5) % 7
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0 - offset, to: start) }
    }
}
