import Foundation

struct Entry: Codable, Identifiable, Equatable, Sendable {
  var id = UUID().uuidString
  var title = ""
  var start: Date
  var end: Date
  var allDay = false
  var category = 0
  var alarm = -1
  var notes = ""
  var source: String?
  var revision: Date?
  var locked = false
  var tint: Int?
  var reminder: Date? {
    guard alarm >= 0 else { return nil }
    let base = allDay && source == nil ? Days.at(start, 9) : start
    return base.addingTimeInterval(-Double(alarm) * 60)
  }
  func overlaps(_ d: Date) -> Bool {
    start < Days.add(d, 1) && (end > d || start >= d && start == end)
  }
  func time(on date: Date) -> String {
    if allDay { return "全天" }
    let next = Days.add(date, 1)
    return (start < date ? "续" : Days.clock(start)) + " – "
      + (end > next ? "次日" : end == next ? "24:00" : Days.clock(end))
  }
  static func fresh(_ date: Date, alarm: Int, now: Date = Date()) -> Entry {
    let nextHour = Days.cal.dateInterval(of: .hour, for: now)?.end ?? now
    let t =
      Days.cal.isDate(now, inSameDayAs: date) && nextHour < Days.add(date, 1)
      ? nextHour : Days.at(date, 10)
    return Entry(start: t, end: t.addingTimeInterval(3600), alarm: alarm)
  }
}
struct FileStore {
  let url: URL
  func load() throws -> [Entry] {
    guard FileManager.default.fileExists(atPath: url.path) else { return [] }
    return try JSONDecoder().decode([Entry].self, from: Data(contentsOf: url))
  }
  func write(_ list: [Entry]) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    try JSONEncoder().encode(list).write(to: url, options: .atomic)
  }
}
enum DesktopScope: String, CaseIterable {
  case current, all

  var title: String {
    switch self {
    case .current: return "仅在当前桌面显示"
    case .all: return "在所有桌面显示"
    }
  }
}

struct Preferences: Codable {
  // Older preferences.v1 records have no scope. Keep their other fields intact.
  private var desktopScopeValue: String?
  var desktopScope: DesktopScope {
    get { desktopScopeValue.flatMap(DesktopScope.init(rawValue:)) ?? .current }
    set { desktopScopeValue = newValue.rawValue }
  }
  var theme = 0
  var opacity = 0.74
  var blur = 0.96
  var tint = -1
  var lunar = true
  var festival = true
  var terms = true
  var offDays = true
  var sunday = false
  var privacy = false
  var lock = false
  var visible = true
  var synced = false
  var defaultAlarm = 15
  var hiddenSources: Set<String> = []
  var target = ""
}
