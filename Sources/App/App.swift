import Combine
import EventKit
import SwiftUI
import UserNotifications

final class DesktopPanel: NSPanel {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}
final class DesktopHost: NSHostingView<CalendarView> {
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate,
  NSWindowDelegate, NSPopoverDelegate
{
  private var desktop: DesktopPanel!
  private var status: NSStatusItem!
  private var popover = NSPopover()
  private var settings: NSWindow?
  private var editor: NSWindow?
  private var model: Model!
  private var refreshWork: DispatchWorkItem?
  private var monitor: Any?
  private var feedback: AnyCancellable?
  private let demo = CommandLine.arguments.contains("--demo")
  private var previousVisible = false
  func applicationDidFinishLaunching(_ notification: Notification) {
    if !demo, let id = Bundle.main.bundleIdentifier,
      let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: {
        $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
      })
    {
      other.activate(options: [])
      NSApp.terminate(nil)
      return
    }
    NSApp.setActivationPolicy(.accessory)
    model = Model(demo: demo)
    model.openSettings = { [weak self] tab in self?.showSettings(tab) }
    model.edit = { [weak self] item in self?.showEditor(item) }
    model.menu = { [weak self] in self?.menu() }
    model.move = { [weak self] origin, finished in self?.drag(origin, finished: finished) }
    model.place = { [weak self] corner in self?.place(corner) }
    configureStatus()
    let view = CalendarView(model: model, mini: false)
    desktop = DesktopPanel(
      contentRect: NSRect(x: 0, y: 0, width: view.width, height: view.height),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    desktop.title = "日序桌面日历"
    desktop.isReleasedWhenClosed = false
    desktop.hidesOnDeactivate = false
    desktop.isFloatingPanel = false
    desktop.isOpaque = false
    desktop.hasShadow = true
    desktop.backgroundColor = .clear
    desktop.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    desktop.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    desktop.isMovable = false
    desktop.contentView = DesktopHost(rootView: view)
    restorePosition()
    apply()
    model.onPreferences = { [weak self] in self?.apply() }
    let center = NotificationCenter.default
    center.addObserver(self, selector: #selector(roll), name: .NSCalendarDayChanged, object: nil)
    center.addObserver(
      self, selector: #selector(roll), name: .NSSystemTimeZoneDidChange, object: nil)
    center.addObserver(
      self, selector: #selector(storeChanged), name: .EKEventStoreChanged, object: nil)
    center.addObserver(
      self, selector: #selector(screenChanged),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(roll), name: NSWorkspace.didWakeNotification, object: nil)
    if !demo { UNUserNotificationCenter.current().delegate = self }
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
      guard let self else { return e }
      let key = e.charactersIgnoringModifiers
      if e.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.command) {
        switch key {
        case "q":
          NSApp.terminate(nil)
          return nil
        case ",":
          self.showSettings(0)
          return nil
        case "n":
          self.showEditor(nil)
          return nil
        case "t":
          self.model.select(self.model.today)
          return nil
        default: break
        }
      }
      if e.keyCode == 53 && self.popover.isShown {
        self.popover.close()
        return nil
      }
      return e
    }
    configureEditMenu()
    feedback = model.$message.filter { !$0.isEmpty }.receive(on: DispatchQueue.main).sink {
      [weak self] message in
      let alert = NSAlert()
      alert.messageText = "日序"
      alert.informativeText = message
      alert.addButton(withTitle: "知道了")
      NSApp.activate(ignoringOtherApps: true)
      alert.runModal()
      self?.model.message = ""
    }
    if demo && CommandLine.arguments.contains("--show-menu") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.pop() }
    }
    #if SMOKE_TEST
      if demo { runSmokeTest() }
    #endif
  }
  private func configureEditMenu() {
    let main = NSMenu()
    let app = NSMenu()
    app.addItem(
      withTitle: "退出日序", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    let appItem = NSMenuItem()
    main.addItem(appItem)
    appItem.submenu = app
    let edit = NSMenu(title: "编辑")
    for (t, a, k) in [
      ("撤销", "undo:", "z"), ("重做", "redo:", "Z"), ("剪切", "cut:", "x"), ("复制", "copy:", "c"),
      ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a"),
    ] {
      edit.addItem(withTitle: t, action: NSSelectorFromString(a), keyEquivalent: k)
    }
    let editItem = NSMenuItem()
    main.addItem(editItem)
    editItem.submenu = edit
    NSApp.mainMenu = main
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    model.prefs.visible = true
    pop()
    return true
  }
  func applicationDidBecomeActive(_ notification: Notification) {
    guard model != nil else { return }
    if model.prefs.synced {
      model.sync()
    } else if !demo && EKEventStore.authorizationStatus(for: .event) == .fullAccess {
      model.objectWillChange.send()
    }
  }
  private func apply() {
    let p = model.prefs
    if previousVisible != p.visible {
      previousVisible = p.visible
      if p.visible { desktop.orderFrontRegardless() } else { desktop.orderOut(nil) }
    }
    let appearance: NSAppearance? =
      p.theme == 0 ? nil : NSAppearance(named: p.theme == 1 ? .aqua : .darkAqua)
    for window in [desktop, editor, settings] { window?.appearance = appearance }
    popover.appearance = appearance
  }
  @objc private func screenChanged() {
    popover.close()
    restorePosition()
  }
  private func restorePosition() {
    guard let screen = NSScreen.main else { return }
    let f = screen.visibleFrame
    var origin = DesktopCorner.topRight.origin(size: desktop.frame.size, in: f)
    if !demo, let pos = UserDefaults.standard.string(forKey: "widgetOrigin") {
      let pt = NSPointFromString(pos)
      if NSScreen.screens.contains(where: {
        $0.visibleFrame.contains(NSRect(origin: pt, size: desktop.frame.size))
      }) {
        origin = pt
      }
    }
    desktop.setFrameOrigin(origin)
  }
  private func place(_ corner: DesktopCorner) {
    guard let s = desktop.screen ?? NSScreen.main else { return }
    drag(corner.origin(size: desktop.frame.size, in: s.visibleFrame), finished: true)
  }
  private func drag(_ origin: NSPoint, finished: Bool) {
    guard !model.prefs.lock else { return }
    let proposed = NSRect(origin: origin, size: desktop.frame.size)
    let screen =
      NSScreen.screens.first { $0.frame.contains(NSPoint(x: proposed.midX, y: proposed.midY)) }
      ?? desktop.screen ?? NSScreen.main
    guard let screen else { return }
    let point = finished ? MenuPlacement.origin(frame: proposed, in: screen.visibleFrame) : origin
    desktop.setFrameOrigin(point)
    if finished && !demo {
      UserDefaults.standard.set(NSStringFromPoint(desktop.frame.origin), forKey: "widgetOrigin")
    }
  }
  @objc private func roll() {
    model.rollover()
    drawDate()
  }
  @objc private func storeChanged() {
    DispatchQueue.main.async { [weak self] in
      guard let self, self.model.prefs.synced else { return }
      self.refreshWork?.cancel()
      let work = DispatchWorkItem { [weak self] in self?.model.sync() }
      self.refreshWork = work
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }
  }
  private func configureStatus() {
    status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    if let button = status.button {
      button.target = self
      button.action = #selector(clicked)
      button.sendAction(on: [.leftMouseUp, .rightMouseUp])
      button.toolTip = "日序 · 单击打开月历，右键显示菜单"
      button.setAccessibilityLabel("日序")
    }
    drawDate()
  }
  func popoverWillClose(_ notification: Notification) {
    guard let closing = notification.object as? NSPopover, closing === popover else { return }
    // Release the complete hosting hierarchy when the transient panel goes away.
    popover = NSPopover()
  }
  func windowWillClose(_ notification: Notification) {
    guard let w = notification.object as? NSWindow else { return }
    if w === editor { editor = nil }
    if w === settings { settings = nil }
  }
  private func drawDate() {
    let n = String(Days.cal.component(.day, from: Date())) as NSString
    let img = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { _ in
      NSColor.black.setStroke()
      let box = NSBezierPath(
        roundedRect: NSRect(x: 1.3, y: 1.5, width: 17.4, height: 15.5), xRadius: 3.5, yRadius: 3.5)
      box.lineWidth = 1.45
      box.stroke()
      for x: CGFloat in [5.5, 14.5] {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: x, y: 15.6))
        p.line(to: NSPoint(x: x, y: 18.5))
        p.lineWidth = 1.6
        p.lineCapStyle = .round
        p.stroke()
      }
      let a: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .bold),
        .foregroundColor: NSColor.black,
      ]
      n.draw(at: NSPoint(x: (20 - n.size(withAttributes: a).width) / 2, y: 2.5), withAttributes: a)
      return true
    }
    img.isTemplate = true
    status.button?.image = img
  }
  @objc private func clicked() {
    if NSApp.currentEvent?.type == .rightMouseUp { menu() } else { pop() }
  }
  private func pop() {
    if popover.isShown {
      popover.close()
      return
    }
    guard let b = status.button, let bar = b.window, let screen = bar.screen ?? NSScreen.main else {
      return
    }
    let anchor = bar.convertToScreen(b.convert(b.bounds, to: nil))
    let bounds = MenuPlacement.available(
      visible: screen.visibleFrame, top: screen.frame.maxY - screen.safeAreaInsets.top,
      button: anchor)
    if popover.contentViewController == nil {
      popover.behavior = .transient
      popover.delegate = self
      popover.animates = false
      popover.appearance = desktop.appearance
      // AppKit positions the popover before SwiftUI finishes its first layout.
      // Supply the final size up front so the top edge doesn't grow past the menu bar.
      let calendar = CalendarView(model: model, mini: true)
      let size = MenuPlacement.size(
        content: NSSize(width: calendar.width, height: calendar.height), in: bounds)
      let scale = size.width / calendar.width
      let host = NSHostingController(
        rootView: calendar.scaleEffect(scale).frame(width: size.width, height: size.height))
      host.sizingOptions = []
      host.view.setFrameSize(size)
      host.preferredContentSize = size
      popover.contentViewController = host
      popover.contentSize = size
    }
    popover.show(relativeTo: b.bounds.insetBy(dx: 0, dy: -8), of: b, preferredEdge: .minY)
    constrainPopover(to: bounds)
    DispatchQueue.main.async { [weak self, weak shown = popover] in
      guard let self, shown === self.popover else { return }
      self.constrainPopover(to: bounds)
    }
  }
  private func constrainPopover(to bounds: NSRect) {
    guard popover.isShown, let window = popover.contentViewController?.view.window else { return }
    let origin = MenuPlacement.origin(frame: window.frame, in: bounds)
    if origin != window.frame.origin { window.setFrameOrigin(origin) }
  }
  @objc private func newEvent() { showEditor(nil) }
  @objc private func prefs() { showSettings(0) }
  @objc private func toggle() { model.prefs.visible.toggle() }
  @objc private func resetPosition() {
    if !demo { UserDefaults.standard.removeObject(forKey: "widgetOrigin") }
    restorePosition()
    model.prefs.visible = true
  }
  @objc private func today() { model.select(model.today) }
  @objc private func quit() { NSApp.terminate(nil) }
  private func menu() {
    popover.close()
    let menu = NSMenu()
    func add(_ title: String, _ action: Selector, _ key: String = "") {
      let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
      entry.target = self
    }
    add("新建日程…", #selector(newEvent), "n")
    add("回到今天", #selector(today), "t")
    menu.addItem(.separator())
    add(model.prefs.visible ? "隐藏桌面组件" : "添加到桌面", #selector(toggle))
    add("还原组件位置", #selector(resetPosition))
    add("设置…", #selector(prefs), ",")
    menu.addItem(.separator())
    add("退出日序", #selector(quit), "q")
    if let b = status.button {
      menu.popUp(positioning: nil, at: NSPoint(x: 0, y: b.bounds.maxY + 4), in: b)
    }
  }
  private func window<V: View>(_ title: String, _ view: V) -> NSWindow {
    let controller = NSHostingController(
      rootView: view.environment(\.locale, Locale(identifier: "zh_CN")))
    let w = NSWindow(contentViewController: controller)
    w.styleMask = [.titled, .closable]
    w.titlebarAppearsTransparent = true
    w.title = title
    w.isReleasedWhenClosed = false
    w.delegate = self
    w.standardWindowButton(.zoomButton)?.isHidden = true
    w.standardWindowButton(.miniaturizeButton)?.isHidden = true
    w.setContentSize(controller.view.fittingSize)
    w.level = .floating
    w.center()
    let box = desktop.screen?.visibleFrame ?? .zero
    if desktop.isVisible && desktop.frame.minX - box.minX > w.frame.width + 42 {
      w.setFrameOrigin(
        NSPoint(
          x: desktop.frame.minX - w.frame.width - 20,
          y: max(box.minY, min(desktop.frame.midY - w.frame.height / 2, box.maxY - w.frame.height)))
      )
    }
    return w
  }
  private func present(_ w: NSWindow?) {
    apply()
    NSApp.activate(ignoringOtherApps: true)
    w?.makeKeyAndOrderFront(nil)
  }
  private func showSettings(_ tab: Int) {
    popover.close()
    if settings?.isVisible != true {
      let view = SettingsView(model: model, tab: tab) { [weak self] in self?.settings?.close() }
      settings = window("日序设置", view)
    }
    present(settings)
  }
  private func showEditor(_ entry: Entry?) {
    popover.close()
    if editor?.isVisible != true {
      let view = EditorView(model: model, entry: entry) { [weak self] in self?.editor?.close() }
      editor = window(entry == nil ? "新建日程" : "日程详情", view)
    }
    present(editor)
  }
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound])
  }
  #if SMOKE_TEST
    private func checkDragRegions() {
      // Unit-test the real hosting view's hit regions and handlers without moving the system pointer.
      guard demo, let root = desktop.contentView else { return }
      func handles(_ view: NSView) -> [MoveArea.Area] {
        if let handle = view as? MoveArea.Area { return [handle] }
        return view.subviews.flatMap(handles)
      }
      let areas = handles(root)
      print("Desktop drag regions:", areas.count)
      guard areas.count == 2 else { exit(1) }
      for handle in areas {
        let start = desktop.frame.origin
        let center = handle.convert(NSPoint(x: handle.bounds.midX, y: handle.bounds.midY), to: nil)
        let target = root.hitTest(center)
        let hit = target === handle
        print("Drag region", handle.grip ? "grip" : "weekdays", handle.bounds.size, "hit", hit)
        func event(_ type: NSEvent.EventType, _ dx: CGFloat, _ dy: CGFloat) -> NSEvent {
          NSEvent.mouseEvent(
            with: type, location: NSPoint(x: center.x + dx, y: center.y + dy),
            modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: desktop.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        }
        handle.mouseDown(with: event(.leftMouseDown, 0, 0))
        handle.mouseDragged(with: event(.leftMouseDragged, -90, -50))
        handle.mouseUp(with: event(.leftMouseUp, 0, 0))
        print("Drag position", start, "->", desktop.frame.origin)
        guard hit, desktop.frame.origin == NSPoint(x: start.x - 90, y: start.y - 50) else {
          exit(1)
        }
        desktop.setFrameOrigin(start)
      }
    }
    private func runSmokeTest() {
      Task {
        try? await Task.sleep(for: .seconds(1))
        checkDragRegions()
        print(
          "Desktop visible", desktop.isVisible, "Status visible", status.isVisible, "Button",
          status.button?.bounds.size ?? .zero)
        pop()
        try? await Task.sleep(for: .milliseconds(550))
        let size = popover.contentViewController?.view.bounds.size ?? .zero
        print("Popover:", popover.isShown, size)
        @MainActor func checkPlacement() -> Bool {
          guard let win = popover.contentViewController?.view.window,
            let bar = status.button?.window, let s = bar.screen
          else { return false }
          let bounds = MenuPlacement.available(
            visible: s.visibleFrame, top: s.frame.maxY - s.safeAreaInsets.top, button: bar.frame)
          print(
            "Frame", win.frame, "Visible", s.visibleFrame, "Button", bar.frame, "Fits",
            bounds.contains(win.frame))
          return win.isVisible && bounds.contains(win.frame)
        }
        var fits = checkPlacement()
        model.shift(2)
        try? await Task.sleep(for: .milliseconds(200))
        fits = checkPlacement() && fits
        weak let hosted = popover.contentViewController
        popover.close()
        try? await Task.sleep(for: .milliseconds(500))
        print("Popover closed", !popover.isShown, "Content released", hosted == nil)
        pop()
        try? await Task.sleep(for: .milliseconds(400))
        fits = checkPlacement() && fits
        popover.close()
        if !fits {
          print("FAIL: menu calendar outside screen")
          exit(1)
        }
        showSettings(0)
        try? await Task.sleep(for: .milliseconds(400))
        settings?.close()
        showEditor(nil)
        try? await Task.sleep(for: .milliseconds(400))
        editor?.close()
        try? await Task.sleep(for: .seconds(1))
        print("Windows released", settings == nil && editor == nil)
        let start = clock()
        try? await Task.sleep(for: .seconds(8))
        let cpu = Double(clock() - start) / Double(CLOCKS_PER_SEC) / 8 * 100
        var stats = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
          MemoryLayout.size(ofValue: stats) / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { p in
          p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
          }
        }
        if result == KERN_SUCCESS {
          print(
            "Footprint MiB", Double(stats.phys_footprint) / 1_048_576, "RSS MiB",
            Double(stats.resident_size) / 1_048_576)
        }
        print("CPU percent over 8s", cpu)
        NSApp.terminate(nil)
      }
    }
  #endif
}

@main
struct DayFlow {
  @MainActor static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
}
