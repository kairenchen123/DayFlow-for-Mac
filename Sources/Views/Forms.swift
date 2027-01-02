import EventKit
import ServiceManagement
import SwiftUI

@MainActor func openSystem(_ identifier: String) {
  if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) {
    NSWorkspace.shared.open(url)
  }
}
struct SettingsView: View {
  @ObservedObject var model: Model
  @State var tab: Int
  @State private var login = SMAppService.mainApp.status == .enabled
  @Environment(\.colorScheme) var scheme
  private var prefs: Binding<Preferences> { $model.prefs }
  private var tint: Binding<Color> {
    Binding(
      get: { Color(rgb: model.prefs.tint < 0 ? 0xffffff : model.prefs.tint) },
      set: { model.prefs.tint = NSColor($0).rgb })
  }
  var close: () -> Void
  private var appearance: some View {
    Form {
      Section {
        Picker("外观", selection: prefs.theme) {
          Text("跟随系统").tag(0)
          Text("浅色").tag(1)
          Text("深色").tag(2)
        }
        LabeledContent("背景颜色") {
          HStack(spacing: 9) {
            ForEach([-1, 0xb4d9ff, 0xd6c4ff, 0xffcdbb, 0xb3edce], id: \.self) { v in
              Button {
                model.prefs.tint = v
              } label: {
                Circle().fill(v < 0 ? (scheme == .dark ? .black : .white) : Color(rgb: v)).frame(
                  width: 21, height: 21
                )
                .overlay(Circle().stroke(.secondary.opacity(0.35), lineWidth: 0.5))
                .overlay {
                  if v < 0 { Image(systemName: "circle.lefthalf.filled").font(.system(size: 18)) }
                }
                .padding(2)
                .overlay(
                  Circle().stroke(v == model.prefs.tint ? Color.accentColor : .clear, lineWidth: 2))
              }.buttonStyle(.plain).accessibilityLabel(v < 0 ? "原色" : "预设颜色")
            }
            ColorPicker("自定义", selection: tint, supportsOpacity: false).labelsHidden().frame(
              width: 32)
          }
        }
        LabeledContent("背景不透明度") {
          Slider(value: prefs.opacity, in: 0...1).frame(width: 155)
          Text(model.prefs.opacity.formatted(.percent.precision(.fractionLength(0))))
            .monospacedDigit().frame(width: 44, alignment: .trailing)
        }
        LabeledContent("毛玻璃强度") {
          Slider(value: prefs.blur, in: 0...1).frame(width: 155)
          Text(model.prefs.blur.formatted(.percent.precision(.fractionLength(0)))).monospacedDigit()
            .frame(width: 44, alignment: .trailing)
        }
      }
      Section {
        Toggle("在桌面上显示日历", isOn: prefs.visible)
        Picker("显示范围", selection: prefs.desktopScope) {
          ForEach(DesktopScope.allCases, id: \.self) { scope in
            Text(scope.title).tag(scope)
          }
        }
        Toggle("锁定组件位置", isOn: prefs.lock)
        HStack {
          Text("移动到")
          Spacer()
          ForEach(DesktopCorner.allCases, id: \.self) { corner in
            Button(corner.rawValue) { model.place?(corner) }
          }
        }.disabled(model.prefs.lock || !model.prefs.visible)
        Toggle("隐藏日程标题", isOn: prefs.privacy)
        Button("恢复默认外观") {
          model.prefs.theme = 0
          model.prefs.tint = -1
          model.prefs.opacity = 0.74
          model.prefs.blur = 0.96
        }
      }
    }.formStyle(.grouped)
  }
  private var behavior: some View {
    Form {
      Section {
        Toggle("显示农历", isOn: prefs.lunar)
        Toggle("显示节日", isOn: prefs.festival)
        Toggle("显示二十四节气", isOn: prefs.terms)
        Toggle("显示放假和补班标记", isOn: prefs.offDays)
        Toggle("从周日开始每周", isOn: prefs.sunday)
      }
      Section {
        Picker("新日程默认提醒", selection: prefs.defaultAlarm) {
          ForEach(alarms, id: \.0) { m, label in Text(label).tag(m) }
        }
        Toggle(
          "登录时打开日序",
          isOn: Binding(
            get: { login },
            set: { enabled in
              do {
                if enabled {
                  try SMAppService.mainApp.register()
                } else {
                  try SMAppService.mainApp.unregister()
                }
                login = SMAppService.mainApp.status == .enabled
                if enabled && !login { SMAppService.openSystemSettingsLoginItems() }
              } catch { model.message = "未能修改登录项。" + error.localizedDescription }
            })
        ).disabled(model.demo)
        Text("日序使用系统日历提醒或本机通知。若需持续响铃，请另行在「时钟」中设置闹钟。").foregroundStyle(.secondary).font(.caption)
        Button("打开时钟") { openSystem("com.apple.clock") }
      }
    }.formStyle(.grouped)
  }
  private var calendars: some View {
    Form {
      Section {
        if model.connected {
          LabeledContent("Mac 日历已连接") {
            Button("停止同步") {
              model.prefs.synced = false
              model.prefs.target = ""
            }
          }
          Picker("默认写入", selection: prefs.target) {
            Text("系统默认日历").tag("")
            Text("仅本机 · 日序").tag("local")
            ForEach(model.writable) { c in Text(c.title).tag(c.id) }
          }
        } else {
          Text("允许完全访问后，日序会显示 Mac 日历中的活动。新建日程时可以选择要写入的日历。")
          if EKEventStore.authorizationStatus(for: .event) == .denied {
            Button("打开日历隐私设置") {
              NSWorkspace.shared.open(
                URL(
                  string:
                    "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
            }
          } else {
            Button(model.connecting ? "正在请求权限…" : "连接 Mac 日历…") { model.connect() }.disabled(
              model.connecting || model.demo)
          }
        }
        Text("本机日程单独保存在此 Mac，不会自动上传或复制到其他日历。").font(.caption).foregroundStyle(.secondary)
      }
      if model.connected {
        Section("显示的日历") {
          ForEach(model.sources) { c in
            Toggle(
              isOn: Binding(
                get: { !model.prefs.hiddenSources.contains(c.id) },
                set: { show in
                  if show {
                    model.prefs.hiddenSources.remove(c.id)
                  } else {
                    model.prefs.hiddenSources.insert(c.id)
                    if model.prefs.target == c.id { model.prefs.target = "" }
                  }
                })
            ) {
              HStack {
                Circle().fill(Color(rgb: c.color)).frame(width: 9, height: 9)
                Text(c.title)
                if !c.writable { Text("只读").foregroundStyle(.secondary).font(.caption) }
              }
            }
          }
        }
      }
    }.formStyle(.grouped)
  }
  var body: some View {
    VStack(spacing: 0) {
      Picker("设置", selection: $tab) {
        Text("外观").tag(0)
        Text("通用").tag(1)
        Text("日历同步").tag(2)
      }.pickerStyle(.segmented).labelsHidden().frame(width: 300).padding(.top, 16)
      Group {
        switch tab {
        case 0: appearance
        case 1: behavior
        default: calendars
        }
      }.toggleStyle(.switch).controlSize(.small)
      HStack {
        Button("退出日序") { NSApp.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
        Spacer()
        Button("完成", action: close).keyboardShortcut(.defaultAction)
      }.padding(.horizontal, 22).padding(.bottom, 15)
    }.frame(width: 435, height: 505)
  }
}
struct EditorView: View {
  @ObservedObject var model: Model
  let original: Entry?
  let close: () -> Void
  @State private var draft: Entry
  @State private var error = ""
  @State private var deleting = false
  @State private var saving = false
  @FocusState private var focused: Bool
  init(model: Model, entry: Entry?, close: @escaping () -> Void) {
    self.model = model
    original = entry
    self.close = close
    var e = entry ?? Entry.fresh(model.selected, alarm: model.prefs.defaultAlarm)
    if entry == nil { e.source = model.destination }
    if e.allDay { e.end = Days.add(e.end, -1) }
    _draft = State(initialValue: e)
  }
  var locked: Bool { original?.locked == true }
  var destination: Binding<String> {
    Binding(get: { draft.source ?? "local" }, set: { draft.source = $0 == "local" ? nil : $0 })
  }
  var start: Binding<Date> {
    Binding(
      get: { draft.start },
      set: { d in
        let duration = draft.end.timeIntervalSince(draft.start)
        draft.start = d
        draft.end = d.addingTimeInterval(duration)
      })
  }
  func commit(_ remove: Bool) {
    guard !saving else { return }
    var e = draft
    e.title = e.title.trimmingCharacters(in: .whitespacesAndNewlines)
    if e.allDay {
      e.start = Days.start(e.start)
      e.end = Days.add(Days.start(e.end), 1)
    }
    saving = true
    Task {
      do {
        try await model.change(e, original: original, delete: remove)
        close()
      } catch let issue {
        error = issue.localizedDescription
        saving = false
      }
    }
  }
  private var timing: some View {
    Section {
      Toggle("全天", isOn: $draft.allDay).toggleStyle(.switch).controlSize(.small)
      DatePicker(
        "开始", selection: start,
        displayedComponents: draft.allDay ? [.date] : [.date, .hourAndMinute])
      DatePicker(
        "结束", selection: $draft.end,
        displayedComponents: draft.allDay ? [.date] : [.date, .hourAndMinute])
    }
  }
  private var options: some View {
    Section {
      if original == nil {
        Picker("保存到", selection: destination) {
          Text("仅本机 · 日序").tag("local")
          ForEach(model.writable) { c in Text(c.title).tag(c.id) }
        }
      } else if let id = draft.source {
        LabeledContent("日历", value: model.sources.first(where: { $0.id == id })?.title ?? "Mac 日历")
      }
      if draft.source == nil {
        Picker("分类", selection: $draft.category) {
          ForEach(categories.indices, id: \.self) { i in
            HStack {
              Circle().fill(Color(rgb: palette[i])).frame(width: 9, height: 9)
              Text(categories[i])
            }.tag(i)
          }
        }
      }
      if !locked {
        Picker("提醒", selection: $draft.alarm) {
          ForEach(alarms, id: \.0) { m, label in Text(label).tag(m) }
        }
        if draft.alarm >= 0 {
          Text(reminderText).font(.caption).foregroundStyle(.secondary)
        }
      }
    }
  }
  private var reminderText: String {
    if let fire = draft.reminder, fire <= Date() { return "提醒时间已过，请检查时间。" }
    if draft.source == nil { return draft.allDay ? "本机通知以当天 09:00 为基准。" : "通过本机系统通知提醒。" }
    return draft.allDay ? "日历提醒以当天 00:00 为基准。" : "通过 Mac 日历提醒。"
  }
  var body: some View {
    VStack(spacing: 0) {
      TextField("日程标题", text: $draft.title).font(.system(size: 19, weight: .semibold))
        .textFieldStyle(.plain).focused($focused).padding(.horizontal, 24).padding(.top, 20)
        .disabled(locked)
      Form {
        timing
        options
        Section { TextField("添加备注", text: $draft.notes, axis: .vertical).lineLimit(2...6) }
      }.formStyle(.grouped).disabled(locked || saving)
      if !error.isEmpty {
        Text(error).foregroundStyle(.red).font(.caption).padding(.horizontal, 16)
      }
      if locked {
        Text("只读、重复活动、邀请或复杂提醒，请在系统日历中查看和管理。").font(.caption).foregroundStyle(.secondary).padding(
          .horizontal, 14)
      }
      HStack {
        if original != nil && !locked {
          Button("删除", role: .destructive) { deleting = true }.foregroundStyle(.red)
        }
        Spacer()
        Button(locked ? "关闭" : "取消", action: close).keyboardShortcut(.cancelAction)
        if locked {
          Button("打开日历") { openSystem("com.apple.iCal") }
        } else {
          Button("保存") { commit(false) }.keyboardShortcut(.defaultAction).disabled(
            draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }.padding(18).disabled(saving)
    }.frame(width: 410, height: 500)
      .onAppear { focused = !locked }
      .alert("删除“" + draft.title + "”？", isPresented: $deleting) {
        Button("取消", role: .cancel) {}
        Button("删除", role: .destructive) { commit(true) }
      } message: {
        Text(draft.source == nil ? "将同时移除本机提醒。" : "此操作也会从 Mac 日历中删除这条日程。")
      }
  }
}
