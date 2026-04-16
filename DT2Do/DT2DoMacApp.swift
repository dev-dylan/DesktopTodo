import SwiftUI
import AppKit

struct WindowAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.isOpaque = false
                window.backgroundColor = .clear
                window.orderOut(nil)
            }
        }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

@main
struct DT2DoMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            Color.clear.frame(width: 0, height: 0)
                .background(WindowAccessor())
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    let store = TodoStore()
    var overlayWindows: [NSWindow] = []
    var statusItem: NSStatusItem?
    var popover: NSPopover?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            NSApp.windows.first?.orderOut(nil)
            self.setupOverlayWindows()
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "DT2DoMac")
            button.action = #selector(togglePopover)
            button.target = self
        }

        let p = NSPopover()
        p.contentSize = NSSize(width: 280, height: 180)
        p.behavior = .transient
        p.contentViewController = NSHostingController(rootView: AddTodoView(store: store))
        popover = p
    }

    @objc func togglePopover() {
        guard let button = statusItem?.button, let p = popover else { return }
        if p.isShown {
            p.performClose(nil)
        } else {
            p.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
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
        let y = screenFrame.midY - height / 2 + screenFrame.height * 0.08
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

class TransparentWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
