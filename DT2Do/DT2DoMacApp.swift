import SwiftUI
import AppKit
import Carbon
import Combine
import QuartzCore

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
        .commands {
            CommandGroup(after: .windowArrangement) {
                Button("切换桌面编辑模式") {
                    appDelegate.toggleEditing()
                }
                .keyboardShortcut("e", modifiers: [.option, .command])
                Button("快速新建任务") {
                    appDelegate.showQuickAdd()
                }
                .keyboardShortcut("n", modifiers: [.option, .command])
            }
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    let store = TodoStore()
    var overlayWindows: [TransparentWindow] = []
    var statusItem: NSStatusItem?
    var popover: NSPopover?
    private var hotKey: EventHotKeyRef?
    private var quickAddHotKey: EventHotKeyRef?
    private var hotKeyHandler: EventHandlerRef?
    private var shortcutAvailable = false
    private var quickAddShortcutAvailable = false
    private var quickAddWindow: QuickAddPanel?
    private var quickAddPreviousApplication: NSRunningApplication?
    private var editingWindow: TransparentWindow?
    private var previousApplication: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupGlobalShortcut()
        setupStatusItem()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.setupOverlayWindows()
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let quickAddHotKey { UnregisterEventHotKey(quickAddHotKey) }
        if let hotKeyHandler { RemoveEventHandler(hotKeyHandler) }
    }

    func applicationDidResignActive(_ notification: Notification) {
        closeQuickAdd(restoreFocus: false)
    }

    private func setupGlobalShortcut() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let context = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                var identifier = EventHotKeyID()
                let status = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                    nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier
                )
                guard status == noErr, identifier.signature == 0x44543244,
                      identifier.id == 1 || identifier.id == 2 else {
                    return OSStatus(eventNotHandledErr)
                }
                // Carbon delivers application events on the main event loop.
                MainActor.assumeIsolated {
                    let delegate = Unmanaged<AppDelegate>.fromOpaque(context).takeUnretainedValue()
                    if identifier.id == 1 { delegate.toggleEditing() }
                    else { delegate.showQuickAdd() }
                }
                return noErr
            },
            1, &eventType, context, &hotKeyHandler
        )
        guard handlerStatus == noErr else {
            print("DT2Do: 无法监听全局快捷键，错误 \(handlerStatus)")
            return
        }
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_E), UInt32(optionKey | cmdKey),
            EventHotKeyID(signature: 0x44543244, id: 1),
            GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &hotKey
        )
        shortcutAvailable = status == noErr
        if !shortcutAvailable {
            print("DT2Do: 无法注册 ⌥⌘E，错误 \(status)")
        }
        let quickAddStatus = RegisterEventHotKey(
            UInt32(kVK_ANSI_N), UInt32(optionKey | cmdKey),
            EventHotKeyID(signature: 0x44543244, id: 2),
            GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &quickAddHotKey
        )
        quickAddShortcutAvailable = quickAddStatus == noErr
        if !quickAddShortcutAvailable {
            print("DT2Do: 无法注册 ⌥⌘N，错误 \(quickAddStatus)")
        }
        if !shortcutAvailable && !quickAddShortcutAvailable {
            if let hotKeyHandler { RemoveEventHandler(hotKeyHandler) }
            hotKeyHandler = nil
        }
    }

    func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "DT2Do")
            button.action = #selector(togglePopover)
            button.target = self
            var shortcuts = ["DT2Do"]
            if shortcutAvailable { shortcuts.append("⌥⌘E 编辑桌面") }
            if quickAddShortcutAvailable { shortcuts.append("⌥⌘N 快速新建") }
            button.toolTip = shortcuts.joined(separator: " · ")
        }

        let p = NSPopover()
        p.appearance = NSAppearance(named: .darkAqua)
        p.behavior = .transient
        p.contentViewController = NSHostingController(rootView:
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("展示方式")
                        .font(.system(size: 11))
                        .foregroundStyle(TodoStyle.secondary)
                    PanelLayoutPicker(store: store)
                }
                .padding(24)
                TaskPopupSeparator().padding(.horizontal, 24)
                AddTodoView(store: store, embedded: true)
                TaskPopupSeparator().padding(.horizontal, 24)
                Button(action: { [weak self] in self?.toggleEditing() }) {
                    HStack {
                        Label("切换桌面编辑模式", systemImage: "square.and.pencil")
                        Spacer()
                        if shortcutAvailable { Text("⌥⌘E").foregroundStyle(.secondary) }
                    }
                    .font(.system(size: 12))
                    .padding(24)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if !shortcutAvailable {
                    Text("快捷键暂不可用，请点击上方入口编辑")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .padding([.horizontal, .bottom], 12)
                }
                if !quickAddShortcutAvailable {
                    Text("⌥⌘N 暂不可用，可使用上方表单新建任务")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .padding([.horizontal, .bottom], 12)
                }
            }
            .frame(width: 380)
            .modifier(TaskPopupSurface())
        )
        if let content = p.contentViewController?.view {
            p.contentSize = content.fittingSize
        }
        popover = p
    }

    @objc func toggleEditing() {
        popover?.performClose(nil)
        let quickAddPrevious = quickAddPreviousApplication
        closeQuickAdd(restoreFocus: false)
        if let editingWindow, editingWindow.isEditingRequested {
            finishEditing()
            return
        }
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
            ?? NSScreen.main
        guard let screen,
              let window = editingWindow ?? overlayWindows.first(where: { $0.belongs(to: screen) }) else { return }
        if editingWindow == nil {
            let frontmost = NSWorkspace.shared.frontmostApplication
            previousApplication = frontmost?.processIdentifier == ProcessInfo.processInfo.processIdentifier
                ? quickAddPrevious : frontmost
            editingWindow = window
        }
        overlayWindows.filter { $0 !== window }.forEach { $0.orderOut(nil) }
        window.setEditing(true, animated: true)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    @objc func showQuickAdd() {
        popover?.performClose(nil)
        if let quickAddWindow {
            quickAddWindow.makeKeyAndOrderFront(nil)
            return
        }
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main else { return }
        let frontmost = NSWorkspace.shared.frontmostApplication
        quickAddPreviousApplication = frontmost?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : frontmost
        let window = QuickAddPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.title = "快速新建任务"
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.appearance = NSAppearance(named: .darkAqua)
        window.level = .floating
        window.isFloatingPanel = true
        window.hidesOnDeactivate = false
        // 接收输入时保留前台应用，才能留在其他应用的全屏 Space。
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]
        let close: () -> Void = { [weak self] in self?.closeQuickAdd() }
        window.onCancel = close
        let content = NSHostingView(rootView: AddTodoView(store: store, onAdded: close, onCancel: close))
        let size = content.fittingSize
        let area = screen.visibleFrame
        window.centeringArea = area
        window.delegate = window
        window.contentView = content
        window.setFrame(NSRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2, width: size.width, height: size.height), display: false)
        quickAddWindow = window
        window.makeKeyAndOrderFront(nil)
    }

    func closeQuickAdd(restoreFocus: Bool = true) {
        guard let window = quickAddWindow else { return }
        let previous = quickAddPreviousApplication
        quickAddWindow = nil
        quickAddPreviousApplication = nil
        window.close()
        guard restoreFocus, NSApp.isActive else { return }
        if let previous, !previous.isTerminated {
            NSApp.yieldActivation(to: previous)
            previous.activate(options: [])
        } else if let editingWindow, editingWindow.isEditingRequested {
            editingWindow.makeKeyAndOrderFront(nil)
        }
    }

    func finishEditing(restoreFocus: Bool = true, animated: Bool = true) {
        guard let window = editingWindow else { return }
        window.setEditing(false, animated: animated) { [weak self, weak window] in
            guard let self, let window, self.editingWindow === window else { return }
            self.editingWindow = nil
            let previous = self.previousApplication
            self.previousApplication = nil
            window.resignKey()
            window.resignMain()
            self.overlayWindows.forEach { $0.orderFrontRegardless() }
            if restoreFocus, NSApp.isActive, let previous, !previous.isTerminated {
                NSApp.yieldActivation(to: previous)
                previous.activate(options: [])
            }
        }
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
        closeQuickAdd(restoreFocus: false)
        finishEditing(restoreFocus: false, animated: false)
        overlayWindows.forEach { $0.orderOut(nil) }
        overlayWindows.removeAll()
        setupOverlayWindows()
    }

    func setupOverlayWindows() {
        for screen in NSScreen.screens {
            let window = makeOverlayWindow(for: screen)
            overlayWindows.append(window)
            window.orderFrontRegardless()
        }
    }

    func makeOverlayWindow(for screen: NSScreen) -> TransparentWindow {
        let windowFrame = screen.frame

        let window = TransparentWindow(screen: screen)
        window.setEditing(false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.appearance = NSAppearance(named: .darkAqua)
        window.onFinishEditing = { [weak self] in self?.finishEditing() }
        let content = NSHostingView(rootView: ContentView(
            store: store,
            editingState: window.editingState,
            shortcutAvailable: shortcutAvailable,
            onFinishEditing: { [weak self] in self?.finishEditing() }
        ))
        // 尺寸由窗口决定，不能自动回缩到 SwiftUI 内容的最小尺寸。
        content.sizingOptions = []
        content.frame = CGRect(origin: .zero, size: windowFrame.size)
        content.autoresizingMask = []
        window.installContent(content)
        window.setFrame(windowFrame, display: true)
        return window
    }
}

class DesktopEditingState: ObservableObject {
    @Published var isEditing = false
    @Published var showsCreationButtons = false
    @Published var scale: CGFloat = 1
}

class QuickAddPanel: NSPanel, NSWindowDelegate {
    var onCancel: (() -> Void)?
    var centeringArea = NSRect.zero
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { onCancel?() }

    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isVisible else { return }
            var keyWindow = NSApp.keyWindow
            while let window = keyWindow {
                if window === self { return }
                keyWindow = window.parent
            }
            self.onCancel?()
        }
    }

    func windowDidResize(_ notification: Notification) {
        guard !centeringArea.isEmpty else { return }
        // 内容挂载后可能更新固有高度，浮层仍需保持居中。
        setFrameOrigin(NSPoint(x: centeringArea.midX - frame.width / 2, y: centeringArea.midY - frame.height / 2))
    }
}

class TransparentWindow: NSWindow, NSWindowDelegate {
    let editingState = DesktopEditingState()
    var onFinishEditing: (() -> Void)?
    private let displayID: CGDirectDisplayID?
    private var hostedContent: NSView?
    private var glassView: NSGlassEffectView?
    private let viewport = NSView()
    let presentationView = NSView()
    private var transitionGeneration = 0
    private var transitionLink: CADisplayLink?
    private var transitionStep: ((CFTimeInterval) -> Void)?
    private(set) var isTransitioning = false
    private(set) var isEditingRequested = false

    init(screen: NSScreen) {
        displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
        super.init(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        delegate = self
        viewport.wantsLayer = true
        viewport.autoresizesSubviews = false
        presentationView.wantsLayer = true
        presentationView.autoresizesSubviews = false
        viewport.addSubview(presentationView)
        contentView = viewport
    }

    func belongs(to screen: NSScreen) -> Bool {
        guard let displayID else { return false }
        return (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == displayID
    }

    private var assignedScreen: NSScreen? {
        NSScreen.screens.first(where: { belongs(to: $0) })
    }

    func restoreDisplayFrame() {
        guard !isTransitioning, let target = assignedScreen?.frame else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if frame != target { setFrame(target, display: true) }
        layoutContent()
        editingState.scale = editingState.isEditing ? 0.9 : 1
        glassView?.frame = presentationFrame(scale: editingState.scale)
        CATransaction.commit()
    }

    func installContent(_ content: NSView) {
        hostedContent = content
        presentationView.addSubview(content)
        restoreDisplayFrame()
    }

    private func layoutContent() {
        guard let screen = assignedScreen else { return }
        let size = screen.visibleFrame.size
        viewport.frame = NSRect(origin: .zero, size: frame.size)
        // 原生视图保持一比一坐标；内容缩放交给 SwiftUI 处理命中测试。
        presentationView.frame = presentationFrame(scale: 1)
        let logicalFrame = NSRect(origin: .zero, size: size)
        hostedContent?.frame = logicalFrame
    }

    private func presentationFrame(scale: CGFloat) -> NSRect {
        guard let area = assignedScreen?.visibleFrame else { return .zero }
        let size = NSSize(width: area.width * scale, height: area.height * scale)
        return NSRect(
            x: area.midX - frame.minX - size.width / 2,
            y: area.midY - frame.minY - size.height / 2,
            width: size.width, height: size.height
        )
    }

    private func showGlass(_ show: Bool) {
        if show, glassView == nil {
            let glass = NSGlassEffectView(frame: presentationFrame(scale: editingState.scale))
            glass.style = .clear
            glass.cornerRadius = 22
            glass.tintColor = NSColor.black.withAlphaComponent(0.10)
            glass.autoresizingMask = []
            glass.wantsLayer = true
            glass.alphaValue = 0
            // 玻璃不参与内容的坐标缩放，保持背景采样与屏幕一一对应。
            viewport.addSubview(glass, positioned: .below, relativeTo: presentationView)
            glassView = glass
        } else if !show, let glassView {
            glassView.removeFromSuperview()
            self.glassView = nil
        }
    }

    func windowDidMove(_ notification: Notification) {
        restoreDisplayFrame()
    }

    func windowDidResize(_ notification: Notification) {
        restoreDisplayFrame()
    }

    override var canBecomeKey: Bool { isEditingRequested }
    override var canBecomeMain: Bool { isEditingRequested }

    @objc private func advanceTransition(_ link: CADisplayLink) {
        transitionStep?(link.targetTimestamp)
    }

    func setEditing(_ isEditing: Bool, animated: Bool = false, completion: (() -> Void)? = nil) {
        let currentScale = editingState.scale
        let glassOpacity = glassView?.alphaValue ?? 0
        let shouldAnimate = animated && isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        transitionGeneration += 1
        let generation = transitionGeneration
        transitionLink?.invalidate()
        transitionLink = nil
        transitionStep = nil
        isTransitioning = true
        isEditingRequested = isEditing
        editingState.showsCreationButtons = false
        ignoresMouseEvents = !isEditing
        if isEditing {
            editingState.isEditing = true
            level = .normal
            showGlass(true)
        }
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let finish = { [weak self] in
            guard let self, self.transitionGeneration == generation, self.isTransitioning else { return }
            self.transitionLink?.invalidate()
            self.transitionLink = nil
            self.transitionStep = nil
            self.isTransitioning = false
            self.glassView?.alphaValue = isEditing ? 1 : 0
            if !isEditing {
                self.editingState.isEditing = false
                self.showGlass(false)
                self.hasShadow = false
                self.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
            }
            self.restoreDisplayFrame()
            self.editingState.showsCreationButtons = isEditing
            completion?()
        }
        guard shouldAnimate, let screen = assignedScreen else { finish(); return }
        // 画布在两种状态下均保持整屏，避免 WindowServer 先移动旧画面再重绘。
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layoutContent()
        glassView?.frame = presentationFrame(scale: currentScale)
        glassView?.alphaValue = glassOpacity
        CATransaction.commit()
        presentationView.layoutSubtreeIfNeeded()
        let duration = 0.38
        let start = CACurrentMediaTime()
        let targetScale: CGFloat = isEditing ? 0.9 : 1
        let targetOpacity: CGFloat = isEditing ? 1 : 0
        // 共用屏幕刷新进度，避免原生玻璃和内容使用不同的动画节奏。
        transitionStep = { [weak self] time in
            guard let self else { return }
            let t = CGFloat(min(max((time - start) / duration, 0), 1))
            let progress = t * t * (3 - 2 * t)
            let scale = currentScale + (targetScale - currentScale) * progress
            let rect = self.presentationFrame(scale: scale)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            self.editingState.scale = scale
            self.glassView?.frame = rect
            self.glassView?.alphaValue = glassOpacity + (targetOpacity - glassOpacity) * progress
            CATransaction.commit()
            if t >= 1 { finish() }
        }
        let link = screen.displayLink(target: self, selector: #selector(advanceTransition(_:)))
        transitionLink = link
        link.add(to: .main, forMode: .common)
        // 屏幕休眠时 display link 可能停发，状态仍需完成收尾。
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: finish)
    }

    override func cancelOperation(_ sender: Any?) {
        onFinishEditing?()
    }
}
