import Foundation

enum Days {
  static var cal: Calendar { Calendar(identifier: .gregorian) }
  static func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
    cal.date(from: DateComponents(year: y, month: m, day: d))!
  }
  static func start(_ d: Date) -> Date { cal.startOfDay(for: d) }
  static func add(_ date: Date, _ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: date)! }
  static func month(_ d: Date) -> Date { cal.dateInterval(of: .month, for: d)!.start }
  static func grid(_ selected: Date, sunday: Bool) -> [Date] {
    let m = month(selected)
    let offset = (cal.component(.weekday, from: m) + (sunday ? 6 : 5)) % 7
    let count = cal.range(of: .day, in: .month, for: m)!.count
    return (0..<max(35, ((count + offset + 6) / 7) * 7)).map { add(m, $0 - offset) }
  }
  static func at(_ d: Date, _ hour: Int) -> Date {
    cal.date(bySettingHour: hour, minute: 0, second: 0, of: d) ?? d
  }
  static func clock(_ d: Date) -> String {
    let c = cal.dateComponents([.hour, .minute], from: d)
    return String(format: "%02d:%02d", c.hour!, c.minute!)
  }
}

struct DayInfo: Identifiable {
  let id: Date
  let year, month, day, weekday: Int
  let lunar, lunarFull, holiday, term, mark: String
  var note: String {
    [holiday, term].filter { !$0.isEmpty }.map { name in
      if let detail = Almanac.notes[name] { return name + " · " + detail }
      if let i = Almanac.terms.firstIndex(of: name) {
        return name + " · 第" + String((i + 22) % 24 + 1) + "个节气"
      }
      return name
    }.joined(separator: "　")
  }
}

enum Almanac {
  static let terms = "小寒 大寒 立春 雨水 惊蛰 春分 清明 谷雨 立夏 小满 芒种 夏至 小暑 大暑 立秋 处暑 白露 秋分 寒露 霜降 立冬 小雪 大雪 冬至"
    .components(separatedBy: " ")
  // Hong Kong Observatory Gregorian-Lunar Calendar Conversion Tables, 2026–2027.
  static let exact = [
    2026: [5, 20, 4, 18, 5, 20, 5, 20, 5, 21, 5, 21, 7, 23, 7, 23, 7, 23, 8, 23, 7, 22, 7, 22],
    2027: [5, 20, 4, 19, 6, 21, 5, 20, 6, 21, 6, 21, 7, 23, 8, 23, 8, 23, 8, 23, 7, 22, 7, 22],
  ]
  static let starts = [
    2025_12_20, 2026_01_19, 2026_02_17, 2026_03_19, 2026_04_17, 2026_05_17, 2026_06_15, 2026_07_14,
    2026_08_13, 2026_09_11, 2026_10_10, 2026_11_09, 2026_12_09, 2027_01_08, 2027_02_06, 2027_03_08,
    2027_04_07, 2027_05_06, 2027_06_05, 2027_07_04, 2027_08_02, 2027_09_01, 2027_09_30, 2027_10_29,
    2027_11_28, 2027_12_28,
  ]
  static let lunarNames = ["正", "二", "三", "四", "五", "六", "七", "八", "九", "十", "冬", "腊"]
  static let numbers =
    "初一 初二 初三 初四 初五 初六 初七 初八 初九 初十 十一 十二 十三 十四 十五 十六 十七 十八 十九 二十 廿一 廿二 廿三 廿四 廿五 廿六 廿七 廿八 廿九 三十"
    .components(separatedBy: " ")
  static let lunarDays = [
    101: "春节", 115: "元宵节", 202: "龙抬头", 505: "端午节", 707: "七夕", 715: "中元节", 815: "中秋节", 909: "重阳节",
    1208: "腊八节",
  ]
  static let fixed = [
    101: "元旦", 214: "情人节", 308: "妇女节", 312: "植树节", 501: "劳动节", 504: "青年节", 601: "儿童节", 701: "建党节",
    801: "建军节", 910: "教师节", 1001: "国庆节", 1224: "平安夜", 1225: "圣诞节",
  ]
  static let notes = [
    "冬至": "北半球白昼最短，民间有吃饺子、汤圆的习俗。", "夏至": "北半球白昼最长，民间有吃夏至面的习俗。", "春节": "正月初一，迎春拜年。",
    "清明": "踏青扫墓，缅怀故人。", "端午节": "五月初五，包粽子、赛龙舟。", "中秋节": "八月十五，赏月团圆。", "除夕": "农历年末，阖家吃年夜饭。",
    "元宵节": "正月十五，赏灯猜谜。", "大雪": "仲冬时节，天气渐寒。", "元旦": "公历新年的第一天。", "重阳节": "九月初九，登高赏菊。",
    "七夕": "七月初七，民间有乞巧的习俗。",
  ]
  // State Council annual holiday notices. Other years intentionally have no inferred days off.
  static let rest = [
    2026: [101...103, 215...223, 404...406, 501...505, 619...621, 925...927, 1001...1007],
    2027: [101...103, 205...213, 403...405, 501...505, 609...609, 915...915, 1001...1007],
  ]
  static let work = [2026: [104, 214, 228, 509, 920, 1010], 2027: [131, 214, 508, 926, 1009]]
  static func lunar(_ d: Date, _ key: Int) -> (Int, Int, Bool) {
    if (2025_12_20...2028_01_19).contains(key), let idx = starts.lastIndex(where: { $0 <= key }) {
      let k = starts[idx]
      let first = Days.date(k / 10000, k / 100 % 100, k % 100)
      return (
        (idx + 10) % 12 + 1,
        Days.cal.dateComponents([.day], from: first, to: Days.start(d)).day! + 1, false
      )
    }
    var c = Calendar(identifier: .chinese)
    c.timeZone = TimeZone(secondsFromGMT: 28800)!
    let noon = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: d)
    var g = Days.cal
    g.timeZone = c.timeZone
    let parts = c.dateComponents([.month, .day], from: g.date(from: noon)!)
    return (parts.month!, parts.day!, parts.isLeapMonth ?? false)
  }
  // Approximate apparent solar longitude at the end of a Beijing civil day.
  static func longitude(_ d: Date) -> Double {
    let t = (d.timeIntervalSince1970 / 86400 + 2440587.5 - 2_451_545) / 36525
    let l = 280.46646 + t * (36000.76983 + t * 0.0003032)
    let m = (357.52911 + t * (35999.05029 - t * 0.0001537)) * .pi / 180
    let c =
      (1.914602 - t * (0.004817 + 0.000014 * t)) * sin(m) + (0.019993 - 0.000101 * t) * sin(2 * m)
      + 0.000289 * sin(3 * m)
    return l + c - 0.00569 - 0.00478 * sin((125.04 - 1934.136 * t) * .pi / 180)
  }
  static func solarTerm(_ y: Int, _ m: Int, _ d: Int) -> String {
    if let data = exact[y] {
      let i = (m - 1) * 2
      return data[i] == d ? terms[i] : data[i + 1] == d ? terms[i + 1] : ""
    }
    var g = Days.cal
    g.timeZone = TimeZone(secondsFromGMT: 28800)!
    let date = g.date(from: DateComponents(year: y, month: m, day: d))!
    let a = floor(longitude(date) / 15)
    let b = floor(longitude(date.addingTimeInterval(86400)) / 15)
    return a == b ? "" : terms[((Int(b) - 19) % 24 + 24) % 24]
  }
  static func info(_ d: Date) -> DayInfo {
    let c = Days.cal.dateComponents([.year, .month, .day, .weekday], from: d)
    let y = c.year!
    let m = c.month!
    let day = c.day!
    let wd = c.weekday!
    let md = m * 100 + day
    let (lm, ld, leap) = lunar(d, y * 10000 + md)
    let month = (leap ? "闰" : "") + lunarNames[lm - 1] + "月"
    let num = numbers[ld - 1]
    var h = (!leap ? lunarDays[lm * 100 + ld] : nil) ?? fixed[md] ?? ""
    if lm == 12 && ld >= 29 {
      let next = Days.add(d, 1)
      let t = Days.cal.dateComponents([.year, .month, .day], from: next)
      if lunar(next, t.year! * 10000 + t.month! * 100 + t.day!).0 == 1 { h = "除夕" }
    }
    if wd == 1 && m == 5 && (8...14).contains(day) { h = "母亲节" }
    if wd == 1 && m == 6 && (15...21).contains(day) && h.isEmpty { h = "父亲节" }
    let mark =
      work[y]?.contains(md) == true
      ? "班" : rest[y]?.contains(where: { $0.contains(md) }) == true ? "休" : ""
    return DayInfo(
      id: Days.start(d), year: y, month: m, day: day, weekday: wd, lunar: ld == 1 ? month : num,
      lunarFull: month + num, holiday: h, term: solarTerm(y, m, day), mark: mark)
  }
}
