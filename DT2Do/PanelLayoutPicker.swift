import SwiftUI

struct PanelLayoutPicker: View {
    @ObservedObject var store: TodoStore

    var body: some View {
        HStack(spacing: 3) {
            ForEach(PanelLayout.allCases) { layout in
                Button { store.panelLayout = layout } label: {
                    Label(layout.title, systemImage: layout.symbol)
                        .font(.system(size: 12, weight: store.panelLayout == layout ? .semibold : .regular))
                        .foregroundStyle(store.panelLayout == layout ? TodoStyle.ink : TodoStyle.secondary)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity)
                        .background(Color.white.opacity(store.panelLayout == layout ? 0.14 : 0), in: RoundedRectangle(cornerRadius: 7))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(layout.title)视图")
                .accessibilityValue(store.panelLayout == layout ? "已选中" : "未选中")
            }
        }
        .padding(3)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
    }
}
