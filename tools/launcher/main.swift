import Cocoa

struct Window: Decodable {
  let id, pid, space: Int
  let app, title, subrole: String
  let accessible, focused, minimized, hidden: Bool
  enum CodingKeys: String, CodingKey {
    case id, pid, space, app, title, subrole
    case accessible = "has-ax-reference"
    case focused = "has-focus"
    case minimized = "is-minimized"
    case hidden = "is-hidden"
  }
  func matches(_ input: String) -> Bool {
    let value = "\(space) \(app) \(title)"
    return input.split(whereSeparator: { $0.isWhitespace }).allSatisfy {
      value.localizedStandardContains(String($0))
    }
  }
}

func yabai(_ args: String...) -> Data? {
  let task = Process()
  let pipe = Pipe()
  task.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/yabai")
  task.arguments = ["-m"] + args
  task.standardOutput = pipe
  do { try task.run() } catch { return nil }
  let data = pipe.fileHandleForReading.readDataToEndOfFile()
  task.waitUntilExit()
  return task.terminationStatus == 0 ? data : nil
}

func windows() -> [Window] {
  guard
    let data = yabai(
      "query", "--windows",
      "id,pid,app,title,space,subrole,has-ax-reference,has-focus,is-minimized,is-hidden"),
    let all = try? JSONDecoder().decode([Window].self, from: data)
  else { return [] }
  return all.filter {
    $0.accessible && $0.subrole == "AXStandardWindow" && $0.space > 0 && $0.pid != Int(getpid())
  }
  .sorted { $0.space < $1.space }
}

func selectWindow(_ selection: Window) -> Bool {
  guard let target = windows().first(where: { $0.id == selection.id && $0.pid == selection.pid })
  else { return false }
  if target.hidden { NSRunningApplication(processIdentifier: pid_t(target.pid))?.unhide() }
  if windows().first(where: { $0.focused })?.space != target.space {
    _ = yabai("space", "--focus", String(target.space))
  }
  for _ in 0..<12 {
    if let data = yabai("query", "--spaces", "index", "--space"),
      let info = try? JSONDecoder().decode([String: Int].self, from: data),
      info["index"] == target.space
    {
      _ = yabai("window", "--focus", String(target.id))
      usleep(50000)
      if windows().contains(where: { $0.id == target.id && $0.focused }) { return true }
    }
    usleep(30000)
  }
  return false
}

final class Panel: NSPanel {
  override var canBecomeKey: Bool { true }
}

final class Picker: NSObject, NSApplicationDelegate, NSTableViewDelegate, NSTableViewDataSource,
  NSTextFieldDelegate, NSWindowDelegate
{
  let panel = Panel(
    contentRect: NSMakeRect(0, 0, 680, 380), styleMask: [.borderless], backing: .buffered,
    defer: false)
  let search = NSTextField()
  let table = NSTableView()
  let status = NSTextField(labelWithString: "")
  var all = [Entry](), hits = [Entry]()
  let output = NSTextView()
  let answerScroll = NSScrollView()
  var request: Task<Void, Never>?
  var question: String? {
    let text = search.stringValue
    return text.hasPrefix("?")
      ? String(text.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines) : nil
  }
  var choosing = false

  func applicationDidFinishLaunching(_ note: Notification) {
    all = catalog()
    let width: CGFloat = 680
    let height = 112 + 58 * CGFloat(min(7, max(3, all.count)))
    let area = NSScreen.main!.visibleFrame
    panel.setFrame(
      NSMakeRect(area.midX - width / 2, area.midY - height / 2 + 40, width, height), display: false)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.level = .floating
    panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    panel.hidesOnDeactivate = false
    panel.delegate = self
    panel.appearance = NSAppearance(named: .darkAqua)
    let view = panel.contentView!
    view.wantsLayer = true
    view.layer?.backgroundColor = NSColor(srgbRed: 0.105, green: 0.12, blue: 0.17, alpha: 1).cgColor
    view.layer?.cornerRadius = 18
    view.layer?.borderWidth = 1
    view.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
    let glass = NSImageView(frame: NSMakeRect(22, height - 44, 22, 22))
    glass.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: "Search")
    glass.contentTintColor = .secondaryLabelColor
    view.addSubview(glass)
    search.frame = NSMakeRect(56, height - 49, 600, 30)
    search.placeholderString = "Search apps and windows, or type ? to ask…"
    search.font = .systemFont(ofSize: 21)
    search.isBordered = false
    search.drawsBackground = false
    search.focusRingType = .none
    search.delegate = self
    search.target = self
    search.action = #selector(choose)
    view.addSubview(search)
    let scroll = NSScrollView(frame: NSMakeRect(10, 44, width - 20, height - 112))
    scroll.drawsBackground = false
    scroll.hasVerticalScroller = true
    scroll.scrollerStyle = .overlay
    let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("window"))
    column.width = width - 20
    table.addTableColumn(column)
    table.headerView = nil
    table.style = .plain
    table.rowHeight = 58
    table.intercellSpacing = .zero
    table.backgroundColor = .clear
    table.delegate = self
    table.dataSource = self
    table.target = self
    table.action = #selector(choose)
    scroll.documentView = table
    view.addSubview(scroll)
    answerScroll.frame = scroll.frame.insetBy(dx: 12, dy: 8)
    answerScroll.drawsBackground = false
    answerScroll.hasVerticalScroller = true
    output.frame = answerScroll.bounds
    output.isEditable = false
    output.isSelectable = true
    output.drawsBackground = false
    output.textContainerInset = NSSize(width: 8, height: 8)
    output.autoresizingMask = [.width]
    output.font = .systemFont(ofSize: 17)
    output.textColor = .labelColor
    answerScroll.documentView = output
    view.addSubview(answerScroll)
    status.frame = NSMakeRect(22, 13, 620, 20)
    status.font = .systemFont(ofSize: 13)
    status.textColor = .secondaryLabelColor
    view.addSubview(status)
    refresh()
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
    panel.makeFirstResponder(search)
  }
  func refresh() {
    request?.cancel()
    request = nil
    answerScroll.isHidden = question == nil
    table.enclosingScrollView?.isHidden = question != nil
    if question != nil {
      hits = []
      output.string =
        "Ask Apple’s on-device model\n\nTry   ? Explain git rebase in two sentences.\n\nOnly your typed question is used. No clipboard or window context."
      status.stringValue =
        "On this Mac     ·     ↵  Ask       Delete ? to return to search       esc  Close"
      return
    }
    hits = searchEntries(all, search.stringValue)
    table.reloadData()
    if !hits.isEmpty {
      table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
      table.scrollRowToVisible(0)
    }
    status.stringValue =
      "\(hits.count) results     ·     ↑ ↓  Select     ↵  Open or focus     ?  Ask locally     esc  Close"
  }
  func controlTextDidChange(_ obj: Notification) { refresh() }
  func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
    switch command {
    case #selector(NSResponder.cancelOperation(_:)): NSApp.terminate(nil)
    case #selector(NSResponder.insertNewline(_:)): choose()
    case #selector(NSResponder.moveDown(_:)), #selector(NSResponder.moveUp(_:)):
      guard !hits.isEmpty else { return true }
      let step = command == #selector(NSResponder.moveDown(_:)) ? 1 : -1
      let row = (table.selectedRow + step + hits.count) % hits.count
      table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
      table.scrollRowToVisible(row)
    default: return false
    }
    return true
  }
  func numberOfRows(in tableView: NSTableView) -> Int { hits.count }
  func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
    let item = hits[row]
    let cell = NSView(frame: NSMakeRect(0, 0, 660, 58))
    let icon = NSImageView(frame: NSMakeRect(14, 10, 38, 38))
    icon.image = NSWorkspace.shared.icon(forFile: item.url.path)
    cell.addSubview(icon)
    func text(_ string: String, _ rect: NSRect, _ font: NSFont, _ color: NSColor) {
      let label = NSTextField(labelWithString: string)
      label.font = font
      label.frame = rect
      label.textColor = color
      label.lineBreakMode = .byTruncatingTail
      cell.addSubview(label)
    }
    text(
      item.app, NSMakeRect(64, 29, 470, 22), .systemFont(ofSize: 16, weight: .semibold), .labelColor
    )
    text(item.detail, NSMakeRect(64, 8, 475, 19), .systemFont(ofSize: 13), .secondaryLabelColor)
    text(
      item.label, NSMakeRect(565, 18, 90, 21), .monospacedSystemFont(ofSize: 14, weight: .medium),
      .systemTeal)
    return cell
  }
  @objc func choose() {
    if let q = question {
      guard !q.isEmpty, request == nil else { return }
      output.string = "Thinking on this Mac…"
      request = Task { @MainActor in
        let result = await answer(q)
        guard !Task.isCancelled else { return }
        output.string = result
        output.scrollRangeToVisible(NSRange(location: 0, length: 0))
        request = nil
      }
      return
    }
    guard hits.indices.contains(table.selectedRow), !choosing else { return }
    choosing = true
    panel.orderOut(nil)
    openEntry(hits[table.selectedRow]) { ok in
      if !ok { NSSound.beep() }
      NSApp.terminate(nil)
    }
  }
  func windowDidResignKey(_ notification: Notification) {
    if !choosing { NSApp.terminate(nil) }
  }
}
if CommandLine.arguments.contains("--check") {
  // Synthetic fixtures only. No window queries, app launches or model requests.
  let chrome = Entry(
    app: "Google Chrome", url: URL(fileURLWithPath: "/Applications/Google Chrome.app"), window: nil,
    destination: 7)
  let win = Window(
    id: 100, pid: 200, space: 3, app: "Ghostty", title: "Project notes",
    subrole: "AXStandardWindow", accessible: true, focused: true, minimized: false, hidden: false)
  let terminal = Entry(
    app: win.app, url: URL(fileURLWithPath: "/Applications/Ghostty.app"), window: win,
    destination: win.space)
  let entries = [chrome, terminal]
  for (input, expected) in [
    ("", "Ghostty"), ("GH", "Ghostty"), ("project notes", "Ghostty"), ("3", "Ghostty"),
    ("gchr", "Google Chrome"), ("7", "Google Chrome"),
  ] {
    guard searchEntries(entries, input).first?.app == expected else {
      print("Search failed for", input)
      exit(1)
    }
  }
  guard searchEntries(entries, "no matches").isEmpty else { exit(1) }
  print("Launcher search checks passed")
  exit(0)
}
let app = NSApplication.shared
if CommandLine.arguments.contains("--check-ai") {
  Task { @MainActor in
    let response = await answer("What is the capital of France? One word.")
    print(response)
    exit(response.localizedCaseInsensitiveContains("Paris") ? 0 : 1)
  }
  app.run()
}
let menu = NSMenu()
let edit = NSMenu(title: "Edit")
for (label, key) in [("Cut", "x"), ("Copy", "c"), ("Paste", "v"), ("Select All", "a")] {
  edit.addItem(
    withTitle: label,
    action: Selector(label == "Select All" ? "selectAll:" : label.lowercased() + ":"),
    keyEquivalent: key)
}
menu.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
app.mainMenu = menu
let picker = Picker()
app.delegate = picker
app.run()
