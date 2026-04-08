import SwiftUI

struct ContentView: View {
    @ObservedObject var store: TodoStore

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("四象限 Todo")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                QuadrantView(quadrant: .doFirst, store: store)
                QuadrantView(quadrant: .schedule, store: store)
                QuadrantView(quadrant: .delegate, store: store)
                QuadrantView(quadrant: .eliminate, store: store)
            }
            .padding(8)
        }
        .background(.ultraThinMaterial)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
