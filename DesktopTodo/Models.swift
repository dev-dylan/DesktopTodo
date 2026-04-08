import Foundation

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
}
