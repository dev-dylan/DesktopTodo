import AppKit
import QuartzCore

@main
struct WindowPlacementCheck {
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let screens = NSScreen.screens.filter { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
            return CGDisplayIsBuiltin(number.uint32Value) != 0
        }
        guard !screens.isEmpty else {
            print("SKIP: 未检测到可用内置屏幕，不在外接屏幕上运行窗口测试")
            return
        }
        print("窗口测试仅使用内置屏幕：\(screens.map(\.localizedName).joined(separator: ", "))")
        let windows = screens.map { screen in
            let window = TransparentWindow(screen: screen)
            window.isOpaque = false
            window.backgroundColor = .clear
            let content = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
            content.autoresizingMask = []
            window.installContent(content)
            window.setEditing(false)
            window.orderFrontRegardless()
            return window
        }
        let originalContent = windows.map { $0.presentationView.subviews[0] }
        defer { windows.forEach { $0.orderOut(nil) } }
        let ordinaryWindow = NSWindow(contentRect: NSRect(x: screens[0].visibleFrame.midX - 160, y: screens[0].visibleFrame.midY - 90, width: 320, height: 180),
                                      styleMask: [.titled], backing: .buffered, defer: false)
        ordinaryWindow.title = "普通窗口层级对照"
        ordinaryWindow.isReleasedWhenClosed = false
        ordinaryWindow.collectionBehavior = [.canJoinAllSpaces, .stationary]
        defer { ordinaryWindow.close() }

        func isInFront(_ front: NSWindow, of back: NSWindow) -> Bool {
            let entries = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
            let numbers = entries.compactMap { ($0[kCGWindowNumber as String] as? NSNumber)?.intValue }
            guard let frontIndex = numbers.firstIndex(of: front.windowNumber),
                  let backIndex = numbers.firstIndex(of: back.windowNumber) else {
                print("窗口可见性：前窗 \(front.windowNumber) visible=\(front.isVisible) activeSpace=\(front.isOnActiveSpace)，后窗 \(back.windowNumber) visible=\(back.isVisible) activeSpace=\(back.isOnActiveSpace)")
                return false
            }
            return frontIndex < backIndex
        }

        func verify(_ step: String) {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            for (index, window) in windows.enumerated() {
                let screen = screens[index]
                let area = screen.visibleFrame
                let expected = screen.frame
                precondition(window.frame == expected, "\(step): 实际 \(window.frame)，预期 \(expected)")
                precondition(window.belongs(to: screens[index]))
                precondition(screens.filter { window.belongs(to: $0) }.count == 1)
                precondition(window.collectionBehavior.contains(.canJoinAllSpaces))
                precondition(!window.collectionBehavior.contains(.moveToActiveSpace))
                precondition(window.ignoresMouseEvents != window.editingState.isEditing)
                precondition(window.editingState.showsCreationButtons == window.editingState.isEditing,
                             "\(step): 新建按钮只应在进入编辑动画完成后显示")
                precondition(originalContent[index].superview === window.presentationView, "切换模式不能重新挂载内容")
                let contentRect = originalContent[index].convert(originalContent[index].bounds, to: nil)
                let screenRect = window.convertToScreen(contentRect)
                let scale: CGFloat = window.editingState.isEditing ? 0.9 : 1
                precondition(abs(screenRect.midX - area.midX) < 0.01 && abs(screenRect.midY - area.midY) < 0.01,
                             "\(step): 内容中心偏移，实际 \(screenRect)，可用区域 \(area)")
                precondition(abs(window.editingState.scale - scale) < 0.0001)
                precondition(window.presentationView.frame.size == window.presentationView.bounds.size, "原生祖先不能缩放坐标")
                precondition(abs(screenRect.width - area.width) < 0.01 && abs(screenRect.height - area.height) < 0.01,
                             "\(step): 内容尺寸与缩放不匹配，实际 \(screenRect)，缩放 \(scale)")
                if window.editingState.isEditing {
                    let glass = window.contentView?.subviews.first as? NSGlassEffectView
                    precondition(glass?.style == .clear)
                    precondition(glass?.contentView == nil, "玻璃与内容需独立合成")
                    precondition(glass?.superview === window.presentationView.superview)
                    let visual = screenRect.insetBy(dx: screenRect.width * (1 - scale) / 2, dy: screenRect.height * (1 - scale) / 2)
                    let expectedGlass = window.convertFromScreen(visual)
                    precondition(abs(glass!.frame.minX - expectedGlass.minX) < 0.01 && abs(glass!.frame.minY - expectedGlass.minY) < 0.01)
                    precondition(abs(glass!.frame.width - expectedGlass.width) < 0.01 && abs(glass!.frame.height - expectedGlass.height) < 0.01)
                    precondition(glass?.bounds.size == glass?.frame.size, "原生玻璃不能做坐标缩放")
                    precondition(area.contains(screenRect), "编辑浮层遮挡菜单栏或 Dock")
                    let origin = originalContent[index].convert(NSPoint.zero, to: window.contentView)
                    let point = originalContent[index].convert(NSPoint(x: 100, y: 100), to: window.contentView)
                    precondition(abs(point.x - origin.x - 100) < 0.01, "原生横向坐标须保持一比一，命中变换由 SwiftUI 处理")
                    precondition(abs(point.y - origin.y - 100) < 0.01, "原生纵向坐标须保持一比一，命中变换由 SwiftUI 处理")
                } else {
                    precondition(window.presentationView.subviews.first === originalContent[index], "退出后不应残留玻璃层")
                }
            }
            print("PASS: \(step), \(screens.count) 屏")
            fflush(stdout)
        }

        verify("初始位置")
        for (index, window) in windows.enumerated() {
            // 模拟系统迁移，分别覆盖仅移动与同时改变尺寸的通知。
            window.setFrameOrigin(NSPoint(x: screens[index].frame.minX + 50, y: screens[index].frame.minY + 30))
            verify("屏幕 \(index + 1) 移动恢复")
            var displaced = screens[(index + 1) % screens.count].frame
            displaced.size.width -= 100
            window.setFrame(displaced, display: true)
            verify("屏幕 \(index + 1) 移动并缩放恢复")

            for _ in 0..<3 {
                window.setEditing(true)
                app.activate()
                window.makeKeyAndOrderFront(nil)
                verify("屏幕 \(index + 1) 进入编辑")
                precondition(window.level == .floating && window.canBecomeKey)
                let area = screens[index].visibleFrame
                ordinaryWindow.setFrameOrigin(NSPoint(x: area.midX - 160, y: area.midY - 90))
                ordinaryWindow.orderFrontRegardless()
                RunLoop.current.run(until: Date().addingTimeInterval(0.05))
                precondition(isInFront(window, of: ordinaryWindow), "编辑面板不能被随后前置的普通窗口遮住")
                let child = NSPanel(contentRect: ordinaryWindow.frame, styleMask: [.borderless], backing: .buffered, defer: false)
                child.isReleasedWhenClosed = false
                window.addChildWindow(child, ordered: .above)
                child.orderFrontRegardless()
                RunLoop.current.run(until: Date().addingTimeInterval(0.05))
                precondition(isInFront(child, of: window), "应用自己的子弹窗应保持在编辑面板之上")
                window.removeChildWindow(child)
                child.close()
                window.setFrameOrigin(screens[(index + 1) % screens.count].frame.origin)
                verify("屏幕 \(index + 1) 编辑中移动恢复")
                window.setEditing(false)
                window.resignKey()
                window.resignMain()
                window.orderBack(nil)
                verify("屏幕 \(index + 1) 退出编辑")
                precondition(!window.canBecomeKey)
                precondition(window.level.rawValue == Int(CGWindowLevelForKey(.desktopWindow)) + 1)
            }

            var enteringCompletions = 0
            var staleExitCompletions = 0
            window.setEditing(true, animated: true) { enteringCompletions += 1 }
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                precondition(!window.editingState.showsCreationButtons, "进入动画开始时不能显示新建按钮")
                let layer = window.presentationView.layer!
                let fixedFrame = window.frame
                let fixedContentFrame = originalContent[index].frame
                var sampledScales: [CGFloat] = []
                let area = screens[index].visibleFrame
                for _ in 0..<9 {
                    RunLoop.current.run(until: Date().addingTimeInterval(0.04))
                    if window.isTransitioning {
                        precondition(!window.editingState.showsCreationButtons, "收拢过程中不能显示新建按钮")
                    }
                    precondition(window.frame == fixedFrame, "动画中不能逐帧改变窗口尺寸")
                    precondition(originalContent[index].frame == fixedContentFrame, "动画中不能重排内容")
                    if let presentation = layer.presentation() {
                        let t = presentation.transform
                        precondition(abs(t.m11 - t.m22) < 0.00001, "横向与纵向缩放必须一致")
                        precondition(abs(presentation.frame.midX - (area.midX - fixedFrame.minX)) < 0.01)
                        precondition(abs(presentation.frame.midY - (area.midY - fixedFrame.minY)) < 0.01)
                        precondition(abs(presentation.opacity - 1) < 0.001, "缩小时内容不能淡出")
                        let scale = window.editingState.scale
                        precondition(abs(presentation.frame.height - area.height) < 0.01)
                        if let previous = sampledScales.last {
                            precondition(scale <= previous + 0.0001, "进入时必须持续缩小")
                        }
                        sampledScales.append(scale)
                    }
                }
                precondition(sampledScales.count >= 6, "需要实际采到缩小的中间帧")
                precondition(sampledScales.first! > 0.97 && sampledScales.last! < 0.93,
                             "需看到 100% 至 90% 的完整收拢幅度，实际采样：\(sampledScales)")
                print("PASS: 屏幕 \(index + 1) 连续缩小 \(sampledScales.first!) → \(sampledScales.last!)，\(sampledScales.count) 个中间帧，等比且全程可见")
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.55))
            precondition(!window.isTransitioning && enteringCompletions == 1)
            precondition(window.editingState.showsCreationButtons, "收拢完成后必须显示新建按钮")
            verify("屏幕 \(index + 1) 缩小动画完成")

            window.setEditing(false, animated: true)
            precondition(!window.editingState.showsCreationButtons, "退出编辑时应立即收起新建按钮")
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let area = screens[index].visibleFrame
                let glass = window.contentView!.subviews.first as! NSGlassEffectView
                var previousScale: CGFloat = 0.9
                var previousOpacity: Float = 1
                var samples = 0
                for _ in 0..<9 {
                    RunLoop.current.run(until: Date().addingTimeInterval(0.04))
                    precondition(window.frame == screens[index].frame, "恢复全程不能改变系统窗口坐标")
                    guard let contentLayer = window.presentationView.layer?.presentation(),
                          let glassLayer = glass.layer?.presentation() else { continue }
                    let scale = window.editingState.scale
                    precondition(scale >= previousScale - 0.0001, "退出时页面必须连续放大")
                    precondition(abs(contentLayer.frame.height - area.height) < 0.01)
                    precondition(abs(contentLayer.frame.midX - (area.midX - window.frame.minX)) < 0.01)
                    precondition(abs(contentLayer.frame.midY - (area.midY - window.frame.minY)) < 0.01)
                    precondition(abs(contentLayer.opacity - 1) < 0.001, "玻璃淡出不能带走文字")
                    let pixel = 1 / window.backingScaleFactor
                    let visual = contentLayer.frame.insetBy(dx: area.width * (1 - scale) / 2, dy: area.height * (1 - scale) / 2)
                    precondition(abs(glassLayer.frame.minX - visual.minX) <= pixel && abs(glassLayer.frame.minY - visual.minY) <= pixel,
                                 "玻璃与内容应同步移动：玻璃 \(glassLayer.frame)，内容 \(contentLayer.frame)")
                    precondition(abs(glassLayer.frame.width - visual.width) <= 2 * pixel && abs(glassLayer.frame.height - visual.height) <= 2 * pixel,
                                 "玻璃与内容应同步缩放：玻璃 \(glassLayer.frame)，内容 \(contentLayer.frame)")
                    precondition(glassLayer.opacity <= previousOpacity + 0.0001, "玻璃应连续淡出")
                    previousScale = scale
                    previousOpacity = glassLayer.opacity
                    samples += 1
                }
                precondition(samples >= 6 && previousScale > 0.97 && previousOpacity < 0.1)
                print("PASS: 屏幕 \(index + 1) 连续恢复，\(samples) 个居中等比帧，玻璃淡出且文字保持可见")
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.55))
            verify("屏幕 \(index + 1) 恢复动画完成")
            window.setEditing(true)

            window.setEditing(false, animated: true) { staleExitCompletions += 1 }
            RunLoop.current.run(until: Date().addingTimeInterval(0.04))
            window.setEditing(true, animated: true)
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                precondition(!window.editingState.showsCreationButtons, "反向进入也应等待收拢完成再显示按钮")
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.55))
            verify("屏幕 \(index + 1) 动画中反向")
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                precondition(staleExitCompletions == 0, "过期退出回调不能隐藏正在编辑的窗口")
            }

            window.setEditing(false, animated: true)
            window.setEditing(true, animated: true)
            window.setEditing(false, animated: false)
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
            precondition(!window.isTransitioning)
            verify("屏幕 \(index + 1) 连续切换后立即恢复")
        }
    }
}
