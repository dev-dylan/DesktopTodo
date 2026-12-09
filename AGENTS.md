# DT2Do Mac

macOS 桌面四象限 Todo 应用，基于 SwiftUI + AppKit。

## 项目结构

```
DT2Do/
├── DT2DoMacApp.swift # 入口、AppDelegate、窗口管理
├── ContentView.swift      # 主界面：标题 + 四象限网格
├── QuadrantView.swift     # 单个象限视图 + 行视图 TodoRowView
├── Models.swift           # TodoItem 数据模型、Quadrant 枚举
└── TodoStore.swift        # 状态管理，UserDefaults 持久化
```

## 架构设计

- `AppDelegate` 手动创建 `NSWindow`，不使用 SwiftUI WindowGroup 管理窗口
- `TodoStore` 在 AppDelegate 中单例创建，通过 `@ObservedObject` 传入各视图（多屏共享同一数据）
- 每个屏幕创建独立的 `TransparentWindow`，监听 `NSApplication.didChangeScreenParametersNotification` 响应插拔显示器

## 窗口配置

- 层级：`CGWindowLevelForKey(.desktopWindow) + 1`，在桌面壁纸上方、所有应用窗口下方
- 无边框透明：`styleMask = [.borderless]`，`isOpaque = false`，`backgroundColor = .clear`
- 尺寸：与所在屏幕的 `frame` 一致，铺满整屏；内容避开菜单栏和 Dock
- `collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]`，所有 Space 可见

## 当前状态

- [x] 四象限布局直接叠在桌面壁纸上，无面板背景和玻璃容器，文字图标带轻微阴影，分隔线浅淡且无阴影
- [x] 多屏支持，数据共享
- [x] 每屏窗口铺满整个屏幕，内容避开菜单栏和 Dock
- [x] 每象限预留 10 条任务高度（minHeight: 260）
- [x] 任务持久化（UserDefaults）
- [ ] 编辑交互待定（窗口在最底层无法获取键盘焦点，需要另行设计）

## 协作约定

- 自动化 UI、窗口、动效及弹窗测试仅使用电脑内置屏幕，不在外接屏幕创建、前置、切换或移动测试窗口。即使鼠标位于外接屏幕，测试也必须固定到内置屏幕；未检测到可用内置屏幕时跳过并说明原因，禁止回退到外接屏幕。外接屏和多屏组合由用户手动验收。
- 与用户协作时，默认始终使用中文回复；只有用户明确要求其他语言时才切换
- 当用户明确说“提交代码”时，除了执行提交流程，如果本次提交包含应用代码改动，还要运行 `script/build_and_install.sh --open`，将本次构建产物 `DT2Do.app` 直接复制到 `/Applications`，并在替换完成后主动打开 App；如果本次提交只涉及文档、协作约定、注释或其他非代码逻辑改动，则不需要执行构建替换流程
- 复制前如果检测到当前 `DT2Do.app` 正在运行，需要先正常退出；若未退出，再强制关闭后再复制
- 如果构建或复制失败，需要明确说明失败原因，不能跳过这一步

## 待解决

- 窗口在桌面层级时按钮/输入框无法交互，编辑入口需要设计（如菜单栏、独立编辑窗口等）
- SourceKit 报的 "Cannot find type in scope" 均为误报，同 target 编译正常
