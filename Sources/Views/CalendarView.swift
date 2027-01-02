import AppKit
import SwiftUI

struct Blur: NSViewRepresentable {
  var strength: Double
  func makeNSView(context: Context) -> NSVisualEffectView {
    let v = NSVisualEffectView()
    v.material = .underWindowBackground
    v.blendingMode = .behindWindow
    v.state = .active
    v.alphaValue = strength
    return v
  }
  func updateNSView(_ v: NSVisualEffectView, context: Context) {
    if v.alphaValue != strength { v.alphaValue = strength }
  }
}
struct MoveArea: NSViewRepresentable {
  let model: Model
  var grip = false
  class Area: NSView {
    var move: ((NSPoint, Bool) -> Void)?
    var grip = false
    private var offset: NSPoint?
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
      offset = event.locationInWindow
      NSCursor.closedHand.set()
    }
    override func mouseDragged(with event: NSEvent) { track(event, finished: false) }
    override func mouseUp(with event: NSEvent) {
      track(event, finished: true)
      offset = nil
      NSCursor.openHand.set()
    }
    private func track(_ event: NSEvent, finished: Bool) {
      guard let offset, let window else { return }
      let p = window.convertPoint(toScreen: event.locationInWindow)
      move?(NSPoint(x: p.x - offset.x, y: p.y - offset.y), finished)
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func draw(_ dirtyRect: NSRect) {
      guard grip else { return }
      NSColor.secondaryLabelColor.withAlphaComponent(0.55).setFill()
      for x in [-6.0, 0.0, 6.0] {
        for y in [-3.0, 3.0] {
          let dot = NSRect(x: bounds.midX + x - 1.5, y: bounds.midY + y - 1.5, width: 3, height: 3)
          NSBezierPath(ovalIn: dot).fill()
        }
      }
    }
  }
  func makeNSView(context: Context) -> Area {
    let area = Area()
    area.grip = grip
    area.toolTip = "按住并拖动桌面日历"
    area.setAccessibilityLabel("拖动桌面日历")
    return area
  }
  func updateNSView(_ v: Area, context: Context) { v.move = model.move }
}
struct IconButton: View {
  let name, title: String
  var size: CGFloat = 15
  var circle = false
  let tap: () -> Void
  @State private var hover = false
  var body: some View {
    Button(action: tap) {
      Image(systemName: name).font(.system(size: size, weight: .medium))
        .frame(width: 28, height: 28)
        .background(
          circle
            ? Color.primary.opacity(hover ? 0.14 : 0.065) : Color.primary.opacity(hover ? 0.08 : 0),
          in: Circle()
        )
        .contentShape(Rectangle())
    }.buttonStyle(.plain).help(title).accessibilityLabel(title).onHover { hover = $0 }
  }
}
struct MonthPicker: View {
  @ObservedObject var model: Model
  @Binding var open: Bool
  @State var year: Int
  var body: some View {
    VStack(spacing: 14) {
      HStack {
        IconButton(name: "chevron.left", title: "上一年") { year = max(1901, year - 1) }
        Spacer()
        Text(String(year) + "年").font(.headline)
        Spacer()
        IconButton(name: "chevron.right", title: "下一年") { year = min(2099, year + 1) }
      }
      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
        ForEach(1...12, id: \.self) { m in
          Button {
            open = false
            model.select(Days.date(year, m, 1))
          } label: {
            Text("\(m)月").frame(width: 44, height: 28)
              .background(
                model.info.month == m && model.info.year == year
                  ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.07),
                in: RoundedRectangle(cornerRadius: 8))
          }.buttonStyle(.plain)
        }
      }
    }.padding(15).frame(width: 250)
  }
}
struct DayCell: View {
  @ObservedObject var model: Model
  let value: DayInfo
  let mini: Bool
  let row: CGFloat
  let month: Int
  @State private var hover = false
  var body: some View {
    let p = model.prefs
    let now = value.id == model.today
    let selected = value.id == model.selected
    let weekend = value.weekday == 1 || value.weekday == 7
    let holiday = p.festival ? value.holiday : ""
    let term = p.terms ? value.term : ""
    let sub = holiday.isEmpty ? (term.isEmpty ? (p.lunar ? value.lunar : "") : term) : holiday
    let outside = value.month != month
    let small = mini || row < 50
    let items = model.grouped[value.id] ?? []
    let size: CGFloat = small ? 23 : 28
    VStack(spacing: 0) {
      Text(String(value.day))
        .font(.system(size: small ? 14 : 17, weight: .medium).monospacedDigit())
        .foregroundStyle(
          now ? Color.white : selected ? .red : weekend ? Color.primary.opacity(0.68) : .primary
        )
        .frame(width: size, height: size)
        .background(now ? Color(red: 0.96, green: 0.21, blue: 0.26) : .clear, in: Circle())
        .overlay(Circle().stroke(selected && !now ? Color.red : .clear, lineWidth: 1.5))
        .opacity(outside && !now ? 0.38 : 1)
        .overlay(alignment: .topTrailing) {
          if p.offDays && !value.mark.isEmpty {
            Text(value.mark).font(.system(size: mini ? 8 : 9, weight: .medium))
              .foregroundStyle(value.mark == "班" ? Color.secondary : Color.red).offset(
                x: mini ? 6 : 8, y: -1)
          }
        }
      Text(sub).font(
        .system(size: small ? 10 : 11, weight: holiday.isEmpty && term.isEmpty ? .regular : .medium)
      )
      .lineLimit(1).minimumScaleFactor(0.8)
      .foregroundStyle(
        !holiday.isEmpty
          ? Color.red
          : !term.isEmpty
            ? Color(nsColor: .systemTeal) : Color.primary.opacity(outside ? 0.34 : 0.63)
      )
      .frame(height: small ? 12 : 14)
      HStack(spacing: 2.5) {
        ForEach(Array(items.prefix(3).enumerated()), id: \.offset) { _, e in
          Circle().fill(Color(rgb: e.tint ?? palette[e.category])).frame(width: 4.5, height: 4.5)
        }
      }.frame(height: small ? 7 : 9)
    }
    .frame(maxWidth: .infinity, minHeight: row, maxHeight: row)
    .background(
      hover ? Color.primary.opacity(0.065) : .clear, in: RoundedRectangle(cornerRadius: 12)
    )
    .contentShape(Rectangle())
    .onHover { hover = $0 }
    .onTapGesture {
      let event = NSApp.currentEvent
      let double = event?.type == .leftMouseUp && event?.clickCount == 2
      model.select(value.id)
      if double { model.edit?(nil) }
    }
    .contextMenu {
      Button("添加日程…") {
        model.select(value.id)
        model.edit?(nil)
      }
      Button("回到今天") { model.select(model.today) }
    }
    .help(
      "\(value.month)月\(value.day)日 · 农历\(value.lunarFull)"
        + (value.note.isEmpty ? "" : " · " + value.note) + " · \(items.count) 项日程"
    )
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(value.month)月\(value.day)日 \(sub) \(items.count) 项日程")
    .accessibilityAddTraits(.isButton)
    .accessibilityAction { model.select(value.id) }
  }
}
struct EventLine: View {
  let entry: Entry
  let date: Date
  let mini, privacy: Bool
  let tap: () -> Void
  @State private var hover = false
  var body: some View {
    Button(action: tap) {
      HStack(spacing: 9) {
        Capsule().fill(Color(rgb: entry.tint ?? palette[entry.category])).frame(
          width: 4, height: 18)
        Text(privacy ? "已安排" : entry.title).font(.system(size: mini ? 13 : 14, weight: .medium))
          .lineLimit(1)
        if entry.alarm >= 0 { Image(systemName: "bell").font(.caption).foregroundStyle(.secondary) }
        if entry.locked { Image(systemName: "lock").font(.caption2).foregroundStyle(.secondary) }
        Spacer(minLength: 2)
        Text(entry.time(on: date)).font(.system(size: mini ? 12 : 13).monospacedDigit())
          .foregroundStyle(.secondary).fixedSize()
      }.frame(height: mini ? 30 : 36).contentShape(Rectangle())
        .background(
          hover ? Color.primary.opacity(0.065) : .clear, in: RoundedRectangle(cornerRadius: 6))
    }.buttonStyle(.plain).onHover { hover = $0 }
  }
}
struct CalendarView: View {
  @ObservedObject var model: Model
  let mini: Bool
  @Environment(\.colorScheme) private var scheme
  @State private var jumping = false
  var width: CGFloat { mini ? 338 : 416 }
  var height: CGFloat { mini ? 464 : 558 }
  private var isDark: Bool {
    let p = model.prefs
    if p.tint >= 0 {
      let r = Double(p.tint >> 16)
      let g = Double((p.tint >> 8) & 255)
      let b = Double(p.tint & 255)
      if r * 0.21 + g * 0.72 + b * 0.07 < 128 { return true }
    }
    return p.theme == 2 || (p.theme == 0 && scheme == .dark)
  }
  var surface: some View {
    let p = model.prefs
    let base: Color = isDark ? Color(rgb: 0x171924) : .white
    let colored = p.tint < 0 ? base : Color(rgb: p.tint)
    return ZStack {
      if mini || (p.blur > 0 && p.opacity < 1) {
        Blur(strength: mini ? 1 : p.blur).allowsHitTesting(false)
      }
      colored.opacity(mini ? 0.85 : p.opacity)
      if isDark && p.tint >= 0 { Color.black.opacity(0.58 * (mini ? 1 : p.opacity)) }
    }
  }
  var header: some View {
    let info = model.info
    return HStack(spacing: 1) {
      Button {
        jumping.toggle()
      } label: {
        Text(String(info.year) + "年" + String(info.month) + "月")
          .font(.system(size: mini ? 18 : 22, weight: .semibold)).tracking(-0.5)
      }.buttonStyle(.plain).fixedSize().layoutPriority(2).help("选择年月")
        .popover(isPresented: $jumping) {
          MonthPicker(model: model, open: $jumping, year: info.year)
        }
      if !mini && !model.prefs.lock {
        MoveArea(model: model, grip: true).frame(minWidth: 30, idealWidth: 50, maxWidth: .infinity)
          .frame(height: 34)
      } else if !mini {
        Image(systemName: "lock.fill").font(.caption).foregroundStyle(.secondary)
          .frame(maxWidth: .infinity).help("位置已锁定，可在设置的外观页解锁")
      } else {
        Spacer()
      }
      IconButton(name: "chevron.left", title: "上个月", size: 12) { model.shift(-1) }
      Button {
        model.select(model.today)
      } label: {
        Text("今天").font(.system(size: 12.5, weight: .medium)).padding(.horizontal, 10).frame(
          height: 26
        )
        .background(.primary.opacity(0.065), in: Capsule())
      }.buttonStyle(.plain)
      IconButton(name: "chevron.right", title: "下个月", size: 12) { model.shift(1) }
      IconButton(name: "gearshape", title: "日序设置", size: 16) { model.openSettings?(0) }.padding(
        .leading, mini ? 2 : 8)
      if mini { IconButton(name: "ellipsis.circle", title: "更多操作", size: 16) { model.menu?() } }
    }.frame(height: mini ? 28 : 34).padding(.horizontal, 5)
  }
  var days: some View {
    let six = model.grid.count > 35
    let row: CGFloat = mini ? (six ? 40 : 45) : (six ? 45 : 54)
    let m = model.info.month
    let week = Array(model.prefs.sunday ? "日一二三四五六" : "一二三四五六日")
    return VStack(spacing: 0) {
      HStack(spacing: 0) {
        ForEach(week, id: \.self) { wd in
          Text(String(wd)).frame(maxWidth: .infinity)
        }
      }.font(.system(size: mini ? 11 : 12.5, weight: .medium)).foregroundStyle(.secondary)
        .frame(height: mini ? 24 : 30)
        .overlay {
          if !mini && !model.prefs.lock { MoveArea(model: model) }
        }
      VStack(spacing: 0) {
        ForEach(0..<(six ? 6 : 5), id: \.self) { i in
          HStack(spacing: 0) {
            ForEach(model.grid.dropFirst(i * 7).prefix(7)) { value in
              DayCell(model: model, value: value, mini: mini, row: row, month: m)
            }
          }
        }
      }.frame(height: mini ? 240 : 270, alignment: .top)
    }
  }
  var agenda: some View {
    let d = model.info
    let items = model.grouped[model.selected] ?? []
    let p = model.prefs
    let extra = [p.festival ? d.holiday : "", p.terms ? d.term : ""].filter { !$0.isEmpty }
    let note = extra.map { n in n + (Almanac.notes[n].map { " · " + $0 } ?? "") }.joined(
      separator: "　")
    return VStack(alignment: .leading, spacing: 4) {
      Divider()
      HStack(spacing: 8) {
        Text(d.id == model.today ? "今天" : "\(d.month)月\(d.day)日").font(
          .system(size: mini ? 14 : 16, weight: .semibold))
        Text("周" + String(Array("日一二三四五六")[d.weekday - 1]) + (p.lunar ? " · 农历" + d.lunarFull : ""))
          .font(.system(size: 12)).foregroundStyle(.secondary)
        Spacer()
        IconButton(name: "plus", title: "新建日程", size: 16, circle: true) { model.edit?(nil) }
      }.padding(.top, mini ? 1 : 6)
      if !extra.isEmpty {
        Text(note).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2).fixedSize(
          horizontal: false, vertical: true
        ).help(note)
      }
      if items.isEmpty {
        VStack(spacing: 7) {
          Button("暂无日程，点击添加") { model.edit?(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
          if !model.connected && !model.demo {
            Button("连接 Mac 日历…") { model.openSettings?(2) }.buttonStyle(.link).font(.caption)
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollView {
          LazyVStack(spacing: 0) {
            ForEach(items) { e in
              EventLine(entry: e, date: d.id, mini: mini, privacy: p.privacy) { model.edit?(e) }
            }
          }
        }.id(d.id)
      }
    }.padding(.horizontal, 6)
  }
  var body: some View {
    VStack(spacing: mini ? 6 : 10) {
      header
      days
      agenda
    }.padding(.horizontal, mini ? 13 : 18).padding(.top, mini ? 12 : 18).padding(
      .bottom, mini ? 10 : 14
    )
    .frame(width: width, height: height)
    .background(surface)
    .clipShape(RoundedRectangle(cornerRadius: mini ? 17 : 26, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: mini ? 17 : 26, style: .continuous).strokeBorder(
        .white.opacity(isDark ? 0.21 : 0.55), lineWidth: 1
      ).allowsHitTesting(false)
    )
    .environment(\.colorScheme, isDark ? .dark : .light)
  }
}
