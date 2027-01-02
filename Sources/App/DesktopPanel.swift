import SwiftUI

final class DesktopHost: NSHostingView<CalendarView> {
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class DesktopPanel: NSPanel {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }

  init(calendar: CalendarView) {
    let size = CGSize(width: calendar.width, height: calendar.height)
    super.init(
      contentRect: NSRect(origin: .zero, size: size),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    title = "日序桌面日历"
    isReleasedWhenClosed = false
    hidesOnDeactivate = false
    isFloatingPanel = false
    isOpaque = false
    hasShadow = true
    backgroundColor = .clear
    isMovable = false
    animationBehavior = .none

    isRestorable = false
    isExcludedFromWindowsMenu = true
    level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    applyScope(calendar.model.prefs.desktopScope)
    let host = DesktopHost(rootView: calendar)
    host.wantsLayer = true
    contentView = host
  }

  func applyScope(_ scope: DesktopScope) {
    let behavior: NSWindow.CollectionBehavior
    switch scope {
    case .current:
      // Move with the owning Space, even at desktop level. Do not pin this
      // window across Spaces or re-order it when the active Space changes.
      behavior = [.managed, .ignoresCycle]
    case .all:
      behavior = [
        .canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary, .canJoinAllApplications,
      ]
    }
    if collectionBehavior != behavior { collectionBehavior = behavior }
  }
}
