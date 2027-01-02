import Foundation

enum DesktopCorner: String, CaseIterable {
  case topLeft = "左上"
  case topRight = "右上"
  case bottomLeft = "左下"
  case bottomRight = "右下"

  // Repeated screen notifications during a Space change must not reposition a valid panel.
  // A reconnected display can still reclaim its saved position.
  static func restoredOrigin(
    frame: CGRect, saved: CGPoint?, main: CGRect, displays: [CGRect], keepVisible: Bool
  ) -> CGPoint? {
    if let saved, displays.contains(where: { $0.contains(CGRect(origin: saved, size: frame.size)) }) {
      return saved == frame.origin ? nil : saved
    }
    if keepVisible && displays.contains(where: { $0.contains(frame) }) { return nil }
    let fallback = topRight.origin(size: frame.size, in: main)
    return fallback == frame.origin ? nil : fallback
  }

  func origin(size: CGSize, in area: CGRect) -> CGPoint {
    let x = self == .topLeft || self == .bottomLeft ? area.minX + 30 : area.maxX - size.width - 30
    let y = self == .topLeft || self == .topRight ? area.maxY - size.height - 28 : area.minY + 28
    return MenuPlacement.origin(frame: CGRect(origin: CGPoint(x: x, y: y), size: size), in: area)
  }
}

enum MenuPlacement {
  // All coordinates are in the clicked display's global AppKit coordinate system.
  static func available(visible: CGRect, top: CGFloat, button: CGRect) -> CGRect {
    var area = visible
    area.size.height = max(0, min(visible.maxY, top, button.minY) - visible.minY)
    return area
  }

  static func size(content: CGSize, in area: CGRect) -> CGSize {
    // Leave space for the popover's border and arrow on small displays.
    let scale = min(
      1, max(1, area.width - 36) / content.width, max(1, area.height - 36) / content.height)
    return CGSize(width: content.width * scale, height: content.height * scale)
  }

  static func origin(frame: CGRect, in area: CGRect) -> CGPoint {
    CGPoint(
      x: max(area.minX, min(frame.minX, area.maxX - frame.width)),
      y: max(area.minY, min(frame.minY, area.maxY - frame.height)))
  }
}
