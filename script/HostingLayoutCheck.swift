import AppKit
import SwiftUI
import Combine

// 替代持久化层：使用真实页面与窗口工厂，不访问用户任务或 iCloud。
final class TodoStore: ObservableObject {
    var additions = 0
    @Published var panelLayout = PanelLayout.quadrants
    @Published var items = [
        TodoItem(title: "测试任务：检查窗口缩放后页面仍覆盖完整的四象限区域", quadrant: .doFirst, scheduledDate: Date()),
        TodoItem(title: "测试任务：检查桌面恢复与编辑浮层", quadrant: .schedule)
    ]
    func items(for quadrant: Quadrant) -> [TodoItem] { items.filter { $0.quadrant == quadrant } }
    func add(title: String, quadrant: Quadrant, scheduledDate: Date? = nil) { additions += 1 }
    func toggle(_ item: TodoItem) {}
    func update(_ item: TodoItem, title: String, quadrant: Quadrant? = nil, scheduledDate: Date?) {}
    func schedule(_ item: TodoItem, on date: Date?) {}
    func delete(_ item: TodoItem) {}
}

final class BuiltInDisplayAppDelegate: AppDelegate {
    private let testScreen: NSScreen
    init(screen: NSScreen) {
        testScreen = screen
        super.init()
    }
    override func interactionScreen() -> NSScreen? { testScreen }
}

@main struct HostingLayoutCheck {
    @MainActor static func main() {
        NSApplication.shared.setActivationPolicy(.accessory)
        let screens = NSScreen.screens.filter { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
            return CGDisplayIsBuiltin(number.uint32Value) != 0
        }
        guard let screen = screens.first else {
            print("SKIP: 未检测到可用内置屏幕，不在外接屏幕上运行 SwiftUI 窗口测试")
            return
        }
        print("SwiftUI 窗口测试仅使用内置屏幕：\(screen.localizedName)")
        let delegate = BuiltInDisplayAppDelegate(screen: screen)
        let windows = screens.map { delegate.makeOverlayWindow(for: $0) }
        delegate.overlayWindows = windows
        let hosts = windows.map { $0.presentationView.subviews.first as! NSHostingView<ContentView> }
        windows.forEach { $0.orderFrontRegardless() }
        defer { windows.forEach { $0.orderOut(nil) } }

        func verify(_ label: String) {
            RunLoop.current.run(until: Date().addingTimeInterval(0.6))
            NSApplication.shared.updateWindows()
            for (index, window) in windows.enumerated() {
                let logical = window.presentationView.bounds.size
                let host = hosts[index]
                precondition(abs(host.frame.width - logical.width) < 0.02 && abs(host.frame.height - logical.height) < 0.02,
                             "\(label): 真实 SwiftUI 页面回缩成 \(host.frame.size)，应为 \(logical)")
                precondition(abs(host.bounds.width - logical.width) < 0.02 && abs(host.bounds.height - logical.height) < 0.02)
                let rect = host.convert(host.bounds, to: window.contentView)
                let scale: CGFloat = window.editingState.isEditing ? 0.9 : 1
                precondition(abs(window.editingState.scale - scale) < 0.0001)
                precondition(window.presentationView.frame.size == window.presentationView.bounds.size)
                precondition(abs(rect.width - logical.width) < 0.05 && abs(rect.height - logical.height) < 0.05)
            }
            print("PASS: 真实 SwiftUI 页面 \(label)，\(windows.count) 屏尺寸保持完整")
            fflush(stdout)
        }

        verify("启动")
        for index in windows.indices {
            let window = windows[index]
            for round in 1...3 {
                window.setEditing(true, animated: true)
                verify("屏幕 \(index + 1) 第 \(round) 次进入")
                window.setEditing(false, animated: true)
                verify("屏幕 \(index + 1) 第 \(round) 次退出")
            }
            window.setEditing(true, animated: true)
            RunLoop.current.run(until: Date().addingTimeInterval(0.06))
            window.setEditing(false, animated: true)
            verify("屏幕 \(index + 1) 中途反向后恢复")
        }
        for layout in PanelLayout.allCases {
            delegate.store.panelLayout = layout
            verify("切换到\(layout.title)")
            for window in windows {
                window.setEditing(true, animated: true)
                verify("\(layout.title)进入编辑")
                window.setEditing(false, animated: true)
                verify("\(layout.title)退出编辑")
            }
        }

        let editor = windows[0]
        editor.setEditing(true)
        NSApp.activate()
        editor.makeKeyAndOrderFront(nil)
        let popupViews: [(String, AnyView)] = [
            ("新建任务", AnyView(AddTodoView(store: delegate.store))),
            ("任务管理", AnyView(ManageView(store: delegate.store))),
            ("编辑任务", AnyView(TaskEditorView(item: delegate.store.items[0], store: delegate.store))),
            ("安排日期", AnyView(TaskDateEditor(item: delegate.store.items[0], store: delegate.store)))
        ]
        for (label, view) in popupViews {
            let popup = NSPopover()
            // 此用例只测叠放关系，避免用户切换应用打断层级断言。
            popup.behavior = .applicationDefined
            let controller = NSHostingController(rootView: view)
            popup.contentViewController = controller
            popup.contentSize = controller.view.fittingSize
            popup.show(relativeTo: NSRect(x: hosts[0].bounds.midX, y: hosts[0].bounds.midY, width: 1, height: 1),
                       of: hosts[0], preferredEdge: .maxX)
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
            let child = controller.view.window!
            let entries = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
            let numbers = entries.compactMap { ($0[kCGWindowNumber as String] as? NSNumber)?.intValue }
            precondition(child.level.rawValue >= editor.level.rawValue,
                         "\(label)弹窗层级不能低于编辑面板")
            precondition(numbers.contains(child.windowNumber) && numbers.contains(editor.windowNumber),
                         "\(label)及编辑面板必须可见才能核对叠放关系")
            precondition(numbers.firstIndex(of: child.windowNumber)! < numbers.firstIndex(of: editor.windowNumber)!,
                         "\(label)必须显示在编辑面板上方")
            popup.performClose(nil)
            print("PASS: \(label)实际页面弹窗高于置顶编辑面板")
        }
        editor.setEditing(false)

        func quickPanels() -> [QuickAddPanel] {
            NSApp.windows.compactMap { $0 as? QuickAddPanel }.filter(\.isVisible)
        }
        // 核对呼出时读取的屏幕可用区域。
        let targetArea = screen.visibleFrame
        let additions = delegate.store.additions
        delegate.showQuickAdd()
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        precondition(quickPanels().count == 1)
        let panel = quickPanels()[0]
        precondition(panel.canBecomeKey && !panel.canBecomeMain && panel.level == .modalPanel)
        precondition(panel.styleMask.contains(.nonactivatingPanel) && panel.isFloatingPanel && !panel.hidesOnDeactivate,
                     "快速新建必须能独立接收输入，不激活应用或因应用未激活而隐藏")
        precondition(panel.collectionBehavior.contains([.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]),
                     "快速新建必须允许加入其他应用的全屏 Space")
        let pixel = 1 / panel.backingScaleFactor
        precondition(abs(panel.frame.midX - targetArea.midX) <= pixel && abs(panel.frame.midY - targetArea.midY) <= pixel,
                     "快速新建位置：\(panel.frame)，预期居中：\(targetArea)")
        precondition(screen.visibleFrame.contains(panel.frame), "快速新建必须完整显示在鼠标所在屏幕")
        precondition(windows.allSatisfy { !$0.isEditingRequested && $0.ignoresMouseEvents })
        delegate.showQuickAdd()
        precondition(quickPanels().count == 1 && quickPanels()[0] === panel, "重复快捷键不能新开窗口或清空输入")
        let child = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel], backing: .buffered, defer: false)
        child.isReleasedWhenClosed = false
        panel.addChildWindow(child, ordered: .above)
        child.makeKeyAndOrderFront(nil)
        panel.windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification, object: panel))
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        precondition(quickPanels().count == 1, "弹窗内打开日期等子窗口不能关闭快速新建")
        panel.makeKeyAndOrderFront(nil)
        panel.removeChildWindow(child)
        child.close()
        panel.cancelOperation(nil)
        precondition(quickPanels().isEmpty && delegate.store.additions == additions)
        delegate.showQuickAdd()
        delegate.applicationDidResignActive(Notification(name: NSApplication.didResignActiveNotification))
        precondition(quickPanels().isEmpty, "切到其他应用时应关闭快速新建")
        delegate.toggleEditing()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        precondition(windows.filter(\.isEditingRequested).count == 1)
        delegate.showQuickAdd()
        let activeEditor = windows.first(where: \.isEditingRequested)!
        precondition(activeEditor.level == .floating)
        precondition(quickPanels().count == 1 && quickPanels()[0].level.rawValue > activeEditor.level.rawValue,
                     "快速新建应显示在置顶的编辑面板之上")
        delegate.closeQuickAdd(restoreFocus: false)
        precondition(quickPanels().isEmpty && windows.filter(\.isEditingRequested).count == 1, "快速新建不能改变已有编辑状态")
        delegate.finishEditing(restoreFocus: false, animated: false)
        delegate.showQuickAdd()
        delegate.toggleEditing()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        precondition(quickPanels().isEmpty && windows.filter(\.isEditingRequested).count == 1)
        delegate.finishEditing(restoreFocus: false, animated: false)
        precondition(delegate.store.additions == additions, "打开或取消弹窗不能创建任务")
        print("PASS: 快速新建定位、重复呼出、Esc、失焦关闭、编辑置顶层级和编辑模式互不干扰")
    }
}
