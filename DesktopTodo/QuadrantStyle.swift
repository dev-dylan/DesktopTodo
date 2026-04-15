import SwiftUI

extension Quadrant {
    var accentColor: Color {
        switch self {
        case .doFirst:
            return Color(red: 0.93, green: 0.35, blue: 0.32)
        case .schedule:
            return Color(red: 0.94, green: 0.72, blue: 0.20)
        case .delegate:
            return Color(red: 0.96, green: 0.54, blue: 0.20)
        case .eliminate:
            return Color(red: 0.68, green: 0.70, blue: 0.72)
        }
    }

    var tintGradient: LinearGradient {
        LinearGradient(
            colors: [
                accentColor.opacity(0.22),
                accentColor.opacity(0.06)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
