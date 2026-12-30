import EventKit
import SwiftUI
import UserNotifications

let categories = ["工作", "个人", "生活"]
let palette = [0x1683ff, 0xa556e7, 0x23b675]
let alarms = [
  (-1, "不提醒"), (0, "开始时"), (5, "提前 5 分钟"), (10, "提前 10 分钟"), (15, "提前 15 分钟"), (30, "提前 30 分钟"),
  (60, "提前 1 小时"), (1440, "提前 1 天"),
]

extension Color {
  init(rgb: Int) {
    self.init(
      .sRGB, red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255,
      blue: Double(rgb & 255) / 255)
  }
}
extension NSColor {
  var rgb: Int {
    guard let c = usingColorSpace(.sRGB) else { return palette[0] }
    return Int(c.redComponent * 255) << 16 | Int(c.greenComponent * 255) << 8
      | Int(c.blueComponent * 255)
  }
}

struct Source: Identifiable, Sendable {
  let id, title: String
  let color: Int
  let writable: Bool
}
struct Problem: LocalizedError {
  let errorDescription: String?
  init(_ message: String) { errorDescription = message }
}

// Keep EventKit objects on one actor. Only immutable snapshots reach the views.
actor CalendarBridge {
  private let store = EKEventStore()
  func request() async throws -> Bool { try await store.requestFullAccessToEvents() }
  func read(_ start: Date, _ end: Date, excluding: Set<String>) -> ([Source], [Entry], String) {
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return ([], [], "") }
    let calendars = store.calendars(for: .event)
    let sources = calendars.map {
      Source(
        id: $0.calendarIdentifier, title: $0.title, color: $0.color.rgb,
        writable: $0.allowsContentModifications)
    }
    let shown = calendars.filter { !excluding.contains($0.calendarIdentifier) }
    let dest = store.defaultCalendarForNewEvents?.calendarIdentifier ?? ""
    guard !shown.isEmpty else { return (sources, [], dest) }
    let predicate = store.predicateForEvents(withStart: start, end: end, calendars: shown)
    var entries = [Entry]()
    for e in store.events(matching: predicate) where e.status != .canceled {
      guard let id = e.eventIdentifier, let cal = e.calendar, let s = e.startDate,
        let end = e.endDate
      else { continue }
      let alarm = e.alarms?.first
      let minutes = alarm.map { Int((-$0.relativeOffset / 60).rounded()) } ?? -1
      let fixed =
        !cal.allowsContentModifications || e.hasRecurrenceRules || e.isDetached || e.hasAttendees
        || e.organizer != nil || e.isAllDay && end != Days.add(s, 1) || (e.alarms?.count ?? 0) > 1
        || alarm?.absoluteDate != nil || alarm?.structuredLocation != nil
        || (alarm != nil && !alarms.contains(where: { $0.0 == minutes && minutes >= 0 }))
      let unique = id + "|" + String(s.timeIntervalSinceReferenceDate)
      entries.append(
        Entry(
          id: unique, title: e.title ?? "无标题", start: s, end: end, allDay: e.isAllDay,
          alarm: minutes, notes: e.notes ?? "", source: cal.calendarIdentifier,
          revision: e.lastModifiedDate, locked: fixed, tint: cal.color.rgb))
    }
    return (sources, entries, dest)
  }
  func change(_ item: Entry, original: Entry?, deleting: Bool) throws {
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess, let cid = item.source,
      let cal = store.calendar(withIdentifier: cid), cal.allowsContentModifications
    else { throw Problem("日历不可写，请检查权限或更换日历。") }
    let event: EKEvent
    if let old = original {
      let id = String(old.id.prefix { $0 != "|" })
      guard !old.locked, let existing = store.event(withIdentifier: id),
        existing.calendar.calendarIdentifier == cid, existing.startDate == old.start,
        existing.lastModifiedDate == old.revision, !existing.hasRecurrenceRules,
        !existing.isDetached, !existing.hasAttendees
      else { throw Problem("这条日程已变化或不支持编辑。请关闭窗口并刷新日历。") }
      event = existing
    } else {
      guard !deleting else { throw Problem("找不到原日程。") }
      event = EKEvent(eventStore: store)
      event.calendar = cal
    }
    if deleting {
      try store.remove(event, span: .thisEvent)
      return
    }
    event.title = item.title
    event.startDate = item.start
    event.endDate = item.end
    event.isAllDay = item.allDay
    event.notes = item.notes
    if original?.alarm != item.alarm {
      event.alarms = item.alarm < 0 ? [] : [EKAlarm(relativeOffset: -Double(item.alarm) * 60)]
    }
    try store.save(event, span: .thisEvent)
  }
}

@MainActor
final class Model: ObservableObject {
  @Published var prefs: Preferences {
    didSet {
      if !demo {
        UserDefaults.standard.set(try? JSONEncoder().encode(prefs), forKey: "preferences.v1")
      }
      if oldValue.sunday != prefs.sunday { rebuild() }
      if oldValue.hiddenSources != prefs.hiddenSources || oldValue.synced != prefs.synced { sync() }
      onPreferences?()
    }
  }
  @Published private(set) var selected: Date
  @Published private(set) var today: Date
  @Published private(set) var grid = [DayInfo]()
  @Published private(set) var grouped = [Date: [Entry]]()
  @Published private(set) var sources = [Source]()
  @Published var message = ""
  @Published var connecting = false
  private var local = [Entry]()
  private var remote = [Entry]()
  private var defaultID = ""
  private var generation = 0
  private var fileError = false
  private var bridge: CalendarBridge?
  let file: FileStore
  let demo: Bool
  var onPreferences: (() -> Void)?
  var openSettings: ((Int) -> Void)?
  var edit: ((Entry?) -> Void)?
  var move: ((NSPoint, Bool) -> Void)?
  var place: ((DesktopCorner) -> Void)?
  var menu: (() -> Void)?
  var connected: Bool {
    !demo && prefs.synced && EKEventStore.authorizationStatus(for: .event) == .fullAccess
  }
  var writable: [Source] { sources.filter { $0.writable && !prefs.hiddenSources.contains($0.id) } }
  var destination: String? {
    if prefs.target == "local" { return nil }
    return writable.first(where: { $0.id == prefs.target })?.id
      ?? writable.first(where: { $0.id == defaultID })?.id
  }
  var info: DayInfo { grid.first(where: { $0.id == selected }) ?? Almanac.info(selected) }
  init(demo: Bool, now: Date = Date()) {
    let day = Days.start(now)
    today = day
    selected = day
    self.demo = demo
    let root =
      demo
      ? FileManager.default.temporaryDirectory.appendingPathComponent(
        "DayFlow-Test-\(UUID().uuidString)")
      : URL.applicationSupportDirectory.appendingPathComponent(
        Bundle.main.bundleIdentifier ?? "org.dayflow.calendar")
    file = FileStore(url: root.appendingPathComponent("events.json"))
    prefs =
      demo
      ? Preferences()
      : (try? JSONDecoder().decode(
        Preferences.self, from: UserDefaults.standard.data(forKey: "preferences.v1") ?? Data()))
        ?? Preferences()
    do { local = try file.load() } catch {
      fileError = true
      message = "本地文件读取失败，已暂停写入。" + error.localizedDescription
    }
    if demo {
      local = ["设计周会", "阅读时间", "夜间慢跑"].enumerated().map { i, name in
        let time = Days.at(today, [10, 14, 19][i])
        return Entry(
          title: name, start: time, end: time.addingTimeInterval(3600), category: i,
          alarm: i == 1 ? -1 : 15)
      }
    }
    rebuild()
  }
  func select(_ d: Date) {
    let value = Days.start(d)
    guard (1901...2099).contains(Days.cal.component(.year, from: value)) else { return }
    let changed = Days.month(value) != Days.month(selected)
    selected = value
    if changed { rebuild() }
  }
  func shift(_ n: Int) {
    select(Days.cal.date(byAdding: .month, value: n, to: Days.month(selected))!)
  }
  func rollover() {
    let previous = today
    today = Days.start(Date())
    selected = previous == selected ? today : Days.start(selected)
    rebuild()
  }
  func rebuild() {
    grid = Days.grid(selected, sunday: prefs.sunday).map(Almanac.info)
    remote = []
    sync()
  }
  private func group() {
    var result = [Date: [Entry]]()
    guard let first = grid.first?.id, let last = grid.last?.id else { return }
    let limit = Days.add(last, 1)
    for e in (local + remote).filter({ $0.start < limit && $0.end >= first }).sorted(by: {
      $0.start < $1.start
    }) {
      var t = max(Days.start(e.start), first)
      while t <= last && e.overlaps(t) {
        result[t, default: []].append(e)
        t = Days.add(t, 1)
      }
    }
    grouped = result
  }
  func connect() {
    guard !demo, !connecting else { return }
    connecting = true
    let b = bridge ?? CalendarBridge()
    bridge = b
    Task {
      defer { connecting = false }
      do {
        if try await b.request() {
          prefs.synced = true
          message = ""
          sync()
        } else {
          message = "请在系统设置的「隐私与安全性 → 日历」中允许日序完全访问。"
        }
      } catch { message = error.localizedDescription }
    }
  }
  func sync() {
    generation += 1
    let g = generation
    guard connected, let first = grid.first?.id, let last = grid.last?.id else {
      remote = []
      sources = []
      group()
      return
    }
    group()
    let b = bridge ?? CalendarBridge()
    bridge = b
    Task {
      let snapshot = await b.read(first, Days.add(last, 1), excluding: prefs.hiddenSources)
      guard g == generation, connected else { return }
      sources = snapshot.0
      remote = snapshot.1
      defaultID = snapshot.2
      group()
    }
  }
  func change(_ item: Entry, original: Entry?, delete: Bool = false) async throws {
    if !delete && (item.title.isEmpty || item.end <= item.start) { throw Problem("请填写标题并检查起止时间。") }
    if item.source != nil {
      guard connected, let bridge else { throw Problem("请先连接 Mac 日历。") }
      try await bridge.change(item, original: original, deleting: delete)
    } else {
      guard !fileError else { throw Problem("本地文件无法读取，操作已取消。") }
      var next = local.filter { $0.id != item.id }
      if !delete { next.append(item) }
      try file.write(next)
      local = next
      if !demo { await schedule(item, delete: delete) }
    }
    if !delete { select(item.start) }
    sync()
  }
  private func schedule(_ item: Entry, delete: Bool) async {
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [item.id])
    guard !delete, let fire = item.reminder, fire > Date() else { return }
    do {
      guard try await center.requestAuthorization(options: [.alert, .sound]) else {
        throw Problem("请到系统设置中允许「日序」发送通知。")
      }
      let content = UNMutableNotificationContent()
      content.title = prefs.privacy ? "日程提醒" : item.title
      content.body = item.allDay ? "全天日程" : Days.clock(item.start) + " 开始"
      content.sound = .default
      var components = Days.cal.dateComponents(
        [.year, .month, .day, .hour, .minute, .second], from: fire)
      components.calendar = Days.cal
      let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
      try await center.add(
        UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
    } catch { message = "日程已保存，提醒未启用。" + error.localizedDescription }
  }
}
