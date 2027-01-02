import SwiftUI

// Exercise the real panel off screen. Never switch Spaces, show windows or send system input.
@main
struct PanelChecks {
  @MainActor static func main() {
    NSApplication.shared.setActivationPolicy(.prohibited)
    let model = Model(demo: true, now: Days.date(2027, 1, 2))
    let panel = DesktopPanel(calendar: CalendarView(model: model, mini: false))
    let id = panel.windowNumber
    let level = panel.level.rawValue
    let behavior: NSWindow.CollectionBehavior = [.managed, .ignoresCycle]
    let allDesktops: NSWindow.CollectionBehavior = [
      .canJoinAllSpaces, .stationary, .ignoresCycle, .canJoinAllApplications, .fullScreenAuxiliary,
    ]
    let host = panel.contentView as! DesktopHost
    precondition(level == Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    precondition(level < NSWindow.Level.normal.rawValue)
    precondition(panel.animationBehavior == .none && !panel.hidesOnDeactivate)
    precondition(!panel.canBecomeMain && !panel.canBecomeKey && !panel.isFloatingPanel)
    precondition(panel.styleMask.contains(.nonactivatingPanel) && host.acceptsFirstMouse(for: nil))
    precondition(host.wantsLayer && !panel.isVisible && !panel.ignoresMouseEvents)

    precondition(!panel.isRestorable && panel.isExcludedFromWindowsMenu)
    precondition(panel.collectionBehavior == behavior && model.prefs.desktopScope == .current)
    let frame = panel.frame
    model.onPreferences = { [weak model, weak panel] in
      if let scope = model?.prefs.desktopScope { panel?.applyScope(scope) }
    }
    for scope in [DesktopScope.all, .all, .current, .current] {
      model.prefs.desktopScope = scope
      precondition(panel.collectionBehavior == (scope == .current ? behavior : allDesktops))
      precondition(!panel.isVisible && panel.windowNumber == id && panel.frame == frame)
      precondition(panel.level.rawValue == level && panel.contentView === host)
    }
    let restored = Model(demo: true)
    restored.prefs.desktopScope = .all
    let second = DesktopPanel(calendar: CalendarView(model: restored, mini: false))
    precondition(second.collectionBehavior == allDesktops && !second.isVisible)
    print("PASS: managed current Space, optional all Spaces, no window replacement or reordering")

    func handles(_ view: NSView) -> [MoveArea.Area] {
      if let area = view as? MoveArea.Area { return [area] }
      return view.subviews.flatMap(handles)
    }
    func hasBackdrop(_ view: NSView) -> Bool {
      if let effect = view as? NSVisualEffectView,
        effect.material == .underWindowBackground && effect.blendingMode == .behindWindow
      { return true }
      return view.subviews.contains(where: hasBackdrop)
    }
    func layout() {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.08))
      panel.layoutIfNeeded()
      host.layoutSubtreeIfNeeded()
    }
    layout()
    precondition(hasBackdrop(host))
    let grips = handles(host)
    precondition(grips.count == 2 && grips.contains(where: { $0.grip }))
    for grip in grips {
      let center = grip.convert(NSPoint(x: grip.bounds.midX, y: grip.bounds.midY), to: host.superview)
      precondition(host.hitTest(center) === grip && grip.acceptsFirstMouse(for: nil))
    }
    model.prefs.lock = true
    layout()
    precondition(handles(host).isEmpty)
    model.prefs.lock = false
    model.select(Days.date(2027, 1, 17))
    for (blur, opacity) in [(0.0, 0.7), (1.0, 1.0), (0.9, 0.75)] {
      model.prefs.blur = blur
      model.prefs.opacity = opacity
      layout()
      precondition(hasBackdrop(host) == (blur > 0 && opacity < 1))
      precondition(panel.contentView === host && panel.windowNumber == id)
      precondition(panel.collectionBehavior == behavior && panel.level.rawValue == level)
      precondition(!panel.isVisible && handles(host).count == 2)
    }
    precondition(model.info.day == 17 && model.info.month == 1)
    print("PASS: offscreen desktop level, Spaces, no activation, stable host, both drag regions, lock and date")
  }
}
