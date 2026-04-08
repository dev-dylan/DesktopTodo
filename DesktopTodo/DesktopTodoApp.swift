import SwiftUI
import AppKit

@main
struct DesktopTodoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // 保留一个空 WindowGroup 满足 SwiftUI 要求，实际窗口由 AppDelegate 管理
        WindowGroup {
            Color.clear.frame(width: 0, height: 0)
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    let store = TodoStore()
    var overlayWindows: [NSWindow] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 隐藏 SwiftUI 默认窗口
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            NSApp.windows.first?.orderOut(nil)
            self.setupOverlayWindows()
        }

        // 监听屏幕变化（插拔显示器）
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc func screensChanged() {
        overlayWindows.forEach { $0.orderOut(nil) }
        overlayWindows.removeAll()
        setupOverlayWindows()
    }

    func setupOverlayWindows() {
        for screen in NSScreen.screens {
            let window = makeOverlayWindow(for: screen)
            overlayWindows.append(window)
            window.makeKeyAndOrderFront(nil)
        }
    }

    func makeOverlayWindow(for screen: NSScreen) -> NSWindow {
        let screenFrame = screen.frame
        let width = screenFrame.width * 0.6
        let height = screenFrame.height * 0.6
        let x = screenFrame.midX - width / 2
        let y = screenFrame.midY - height / 2
        let windowFrame = CGRect(x: x, y: y, width: width, height: height)

        let window = TransparentWindow(
            contentRect: windowFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.contentView = NSHostingView(rootView: ContentView(store: store))
        window.setFrame(windowFrame, display: true)
        return window
    }
}

// 透明区域鼠标穿透，有内容区域正常响应
class TransparentWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
