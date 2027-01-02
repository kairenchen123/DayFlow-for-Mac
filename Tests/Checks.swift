import Foundation

@main
struct Checks {
  @MainActor static func main() async throws {
    var legacy = Preferences()
    legacy.opacity = 0.43
    legacy.visible = false
    legacy.lock = true
    legacy.synced = true
    legacy.hiddenSources = ["example"]
    let encoded = try JSONEncoder().encode(legacy)
    precondition(!String(decoding: encoded, as: UTF8.self).contains("desktopScope"))
    var migrated = try JSONDecoder().decode(Preferences.self, from: encoded)
    precondition(migrated.desktopScope == .current)
    for scope in [DesktopScope.all, .current] {
      migrated.desktopScope = scope
      migrated = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(migrated))
      precondition(migrated.desktopScope == scope && !migrated.visible)
      precondition(migrated.lock && migrated.opacity == 0.43 && migrated.synced)
      precondition(migrated.hiddenSources == ["example"])
    }
    print("PASS: backward-compatible desktop scope and persistence of existing preferences")
    let original = CGRect(x: 745, y: 582, width: 364, height: 490)
    let visible = CGRect(x: 0, y: 0, width: 1470, height: 923)
    let anchor = CGRect(x: 907, y: 923, width: 23, height: 33)
    let safe = MenuPlacement.available(visible: visible, top: 924, button: anchor)
    precondition(!safe.contains(original))
    precondition(MenuPlacement.origin(frame: original, in: safe) == CGPoint(x: 745, y: 433))
    let natural = CGSize(width: 338, height: 464)
    precondition(MenuPlacement.size(content: natural, in: safe) == natural)
    for display in [
      visible, CGRect(x: -1280, y: -200, width: 1220, height: 870),
      CGRect(x: 40, y: 956, width: 800, height: 455),
    ] {
      for x in [display.minX, display.midX, display.maxX - 23] {
        let bar = CGRect(x: x, y: display.maxY - 25, width: 23, height: 25)
        let area = MenuPlacement.available(visible: display, top: display.maxY - 32, button: bar)
        let size = MenuPlacement.size(content: natural, in: area)
        var frame = CGRect(
          x: x - 169, y: bar.minY - 330, width: size.width + 26, height: size.height + 26)
        frame.origin = MenuPlacement.origin(frame: frame, in: area)
        precondition(area.contains(frame) && frame.maxY <= bar.minY)
      }
    }
    print(
      "PASS: reproduced 149-point overflow, notch, secondary displays, left/right edges, short screens"
    )
    let widget = CGSize(width: 416, height: 558)
    for display in [visible, CGRect(x: -1280, y: -200, width: 1220, height: 870)] {
      let corners = DesktopCorner.allCases.map { $0.origin(size: widget, in: display) }
      precondition(corners.allSatisfy { display.contains(CGRect(origin: $0, size: widget)) })
      precondition(corners[0].x < corners[1].x && corners[0].y > corners[2].y)
      for p in corners { precondition(NSPointFromString(NSStringFromPoint(p)) == p) }
      let out = CGRect(
        x: display.maxX - 100, y: display.minY - 50, width: widget.width, height: widget.height)
      let stop = MenuPlacement.origin(frame: out, in: display)
      precondition(stop.x == display.maxX - widget.width && stop.y == display.minY)
    }
    print("PASS: desktop placement, four corners, saved positions and drag bounds")
    let external = CGRect(x: -1280, y: 0, width: 1280, height: 800)
    let frame = CGRect(x: -960, y: 160, width: widget.width, height: widget.height)
    let home = DesktopCorner.topRight.origin(size: widget, in: visible)
    for saved in [nil, frame.origin] {
      // The main display may change with focus. Keep the calendar on its own display.
      precondition(DesktopCorner.restoredOrigin(
        frame: frame, saved: saved, main: visible, displays: [visible, external],
        keepVisible: true) == nil)
    }
    precondition(DesktopCorner.restoredOrigin(
      frame: frame, saved: nil, main: visible, displays: [visible, external],
      keepVisible: false) == home)
    precondition(DesktopCorner.restoredOrigin(
      frame: frame, saved: frame.origin, main: visible, displays: [visible],
      keepVisible: true) == home)
    let fallback = CGRect(origin: home, size: widget)
    precondition(DesktopCorner.restoredOrigin(
      frame: fallback, saved: frame.origin, main: visible, displays: [visible, external],
      keepVisible: true) == frame.origin)
    precondition(DesktopCorner.restoredOrigin(
      frame: fallback, saved: nil, main: visible, displays: [visible],
      keepVisible: true) == nil)
    print("PASS: stable Space geometry, explicit reset and display removal/reconnection")
    let date = Days.date
    let a = Almanac.info
    precondition(a(date(2026, 12, 22)).term == "冬至")
    precondition(a(date(2026, 6, 21)).term == "夏至")
    precondition(a(date(2026, 12, 29)).lunarFull == "冬月廿一")
    precondition(a(date(2026, 9, 25)).holiday == "中秋节")
    precondition(a(date(2027, 2, 5)).holiday == "除夕")
    precondition(a(date(2027, 2, 6)).holiday == "春节")
    precondition(a(date(2027, 2, 20)).holiday == "元宵节")
    precondition(a(date(2027, 6, 9)).holiday == "端午节")
    precondition(a(date(2027, 9, 15)).holiday == "中秋节")
    precondition(a(date(2027, 2, 14)).mark == "班")
    precondition(a(date(2027, 2, 12)).mark == "休")
    precondition(a(date(2028, 2, 12)).mark.isEmpty)
    precondition(a(date(2028, 6, 21)).term == "夏至")
    for y in 2024...2030 {
      for m in 1...12 {
        for mode in [true, false] {
          let grid = Days.grid(date(y, m, 11), sunday: mode)
          precondition([35, 42].contains(grid.count))
          precondition(a(grid[0]).weekday == (mode ? 1 : 2))
          precondition(grid.contains(date(y, m, 1)))
          precondition(
            grid.contains(
              Days.add(Days.cal.date(byAdding: .month, value: 1, to: date(y, m, 1))!, -1)))
          precondition(Set(grid).count == grid.count)
        }
      }
    }
    let d = date(2026, 12, 31)
    let next = date(2027, 1, 1)
    let overnight = Entry(title: "跨年", start: Days.at(d, 23), end: Days.at(next, 1), alarm: 30)
    precondition(
      overnight.overlaps(d) && overnight.overlaps(next) && !overnight.overlaps(Days.add(next, 1)))
    precondition(Days.clock(overnight.reminder!) == "22:30")
    var all = Entry(title: "全天", start: d, end: next, allDay: true, alarm: 0)
    precondition(all.overlaps(d) && !all.overlaps(next) && Days.clock(all.reminder!) == "09:00")
    let model = Model(demo: true, now: date(2026, 12, 29))
    defer { try? FileManager.default.removeItem(at: model.file.url.deletingLastPathComponent()) }
    precondition(!model.connected)
    try await model.change(overnight, original: nil)
    try await model.change(all, original: nil)
    precondition(model.grouped[d]?.count == 2 && model.grouped[next]?.count == 1)
    let old = all
    all.title = "更新后的标题"
    try await model.change(all, original: old)
    let saved = try model.file.load()
    precondition(saved.contains(all) && !saved.contains(old))
    try await model.change(all, original: all, delete: true)
    let after = try model.file.load()
    precondition(!after.contains(all) && after.contains(overnight))
    model.shift(1)
    precondition(model.selected == next && model.grouped[next]?.contains(overnight) == true)
    var invalid = overnight
    invalid.end = invalid.start
    do {
      try await model.change(invalid, original: nil)
      fatalError("invalid time was accepted")
    } catch is Problem {}
    print(
      "PASS: 168 grids, holidays, solar terms, date boundaries, alerts, local CRUD and persistence, invalid time"
    )
  }
}
