import AppKit

final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
}

// A tile's decorative labels and icons must never intercept the button click.
final class ResultButton: NSButton {
    override var isFlipped: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }
}

@MainActor
final class Launcher: NSObject, NSApplicationDelegate, NSTextFieldDelegate {
    let panel = Panel(contentRect: NSRect(x: 0, y: 0, width: 790, height: 390),
                      styleMask: [.borderless], backing: .buffered, defer: false)
    let input = NSTextField(frame: NSRect(x: 56, y: 340, width: 580, height: 30))
    let badge = NSTextField(labelWithString: "")
    let hint = NSTextField(labelWithString: "")
    let body = NSView(frame: NSRect(x: 20, y: 54, width: 750, height: 252))
    var snapshot: Snapshot?
    var mode = Mode.type
    var index = 0
    var results = [Target]()
    var generation = 0
    var loading: Task<Snapshot, Never>?
    var ranking: Task<[Target], Never>?
    var queryRevision = 0
    var action: Task<String?, Never>?
    var movedDuringLoad = false
    var response: Task<Void, Never>?
    var pending: Target?
    var submitWhenReady = false
    var searching = false
    var message = ""
    var grid: Bool { input.stringValue.isEmpty }
    var asking: Bool { input.stringValue.hasPrefix("?") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.hasShadow = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        let surface = NSVisualEffectView(frame: panel.contentLayoutRect)
        surface.material = .popover
        surface.blendingMode = .behindWindow
        surface.state = .active
        surface.wantsLayer = true
        surface.layer?.cornerRadius = 22
        surface.layer?.cornerCurve = .continuous
        surface.layer?.masksToBounds = true
        panel.contentView = surface

        let icon = NSImageView(frame: NSRect(x: 24, y: 344, width: 23, height: 23))
        icon.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.contentTintColor = .secondaryLabelColor
        surface.addSubview(icon)
        for y in [318, 45] {
            let line = NSBox(frame: NSRect(x: 0, y: y, width: 790, height: 1))
            line.boxType = .separator
            surface.addSubview(line)
        }
        input.focusRingType = .none
        input.isBordered = false
        input.placeholderString = "Search apps, windows or desktops    ·    ? Ask locally"
        input.font = .systemFont(ofSize: 21)
        input.isBezeled = false
        input.drawsBackground = false
        input.delegate = self
        badge.frame = NSRect(x: 646, y: 344, width: 120, height: 22)
        badge.alignment = .right
        badge.font = .systemFont(ofSize: 13, weight: .semibold)
        badge.textColor = .secondaryLabelColor
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 25, y: 10, width: 740, height: 22)
        for view in [input, badge, hint, body] { panel.contentView?.addSubview(view) }
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handle(event) == true ? nil : event
        }
        show()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel.isVisible { dismiss() } else { show() }
        return false
    }

    func applicationDidResignActive(_ notification: Notification) {
        if panel.isVisible { dismiss() }
    }

    func dismiss() {
        generation += 1
        response?.cancel()
        loading?.cancel()
        loading = nil
        ranking?.cancel()
        ranking = nil
        panel.orderOut(nil)
        pending = nil
        submitWhenReady = false
        searching = false
        snapshot = nil
        results = []
    }

    func show(_ notice: String = "") {
        generation += 1
        let token = generation
        action?.cancel()
        action = nil
        movedDuringLoad = false
        message = notice
        input.stringValue = ""
        mode = .type
        index = 0
        render()
        if let rect = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: rect.midX - 395, y: rect.midY - 195))
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(input)
        let worker = Task.detached(priority: .userInitiated) { Snapshot() }
        loading = worker
        Task {
            let data = await worker.value
            guard generation == token, !worker.isCancelled else { return }
            loading = nil
            snapshot = data
            if let target = pending { execute(target); return }
            if grid, mode == .type, !movedDuringLoad, let n = data.current, (1...10).contains(n) { index = n - 1 }
            if !asking { refresh() }
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        pending = nil
        submitWhenReady = false
        mode = .type
        message = ""
        index = 0
        refresh()
    }

    func refresh() {
        queryRevision += 1
        response?.cancel()
        results = []
        ranking?.cancel()
        ranking = nil
        searching = !grid && !asking
        render()
        guard let data = snapshot, !grid, !asking else { return }
        let revision = queryRevision
        let query = input.stringValue
        let token = generation
        let worker = Task.detached {
            search(query, windows: data.windows ?? [], programs: data.programs)
        }
        ranking = worker
        Task {
            let hits = await worker.value
            guard revision == queryRevision, token == generation, input.stringValue == query else { return }
            ranking = nil
            searching = false
            results = hits
            if submitWhenReady {
                submitWhenReady = false
                if !hits.isEmpty { select(0); return }
            }
            render()
        }
    }

    func handle(_ event: NSEvent) -> Bool {
        guard panel.isKeyWindow, (input.currentEditor() as? NSTextView)?.hasMarkedText() != true else {
            return false
        }
        let key = event.charactersIgnoringModifiers ?? ""
        if event.modifierFlags.contains(.command) {
            let edits = ["a": "selectAll:", "c": "copy:", "x": "cut:", "v": "paste:", "z": "undo:"]
            guard let action = edits[key] else { return false }
            return NSApp.sendAction(NSSelectorFromString(action), to: nil, from: nil)
        }
        if !event.modifierFlags.intersection([.control, .option]).isEmpty { return false }
        if event.keyCode == 53 {
            pending = nil
            submitWhenReady = false
            var value = input.stringValue
            if mode.escape(&value) { dismiss() }
            else {
                input.stringValue = value
                message = ""
                if mode == .navigate { panel.makeFirstResponder(nil) }
                else { panel.makeFirstResponder(input) }
                index = max(0, min(9, (snapshot?.current ?? 1) - 1))
                refresh()
            }
            return true
        }
        if event.keyCode == 36 || event.keyCode == 76 {
            if asking { ask() }
            else if searching { submitWhenReady = true }
            else { select(index) }
            return true
        }
        if let n = mode.jump(key) { execute(.desk(n)); return true }
        if mode == .navigate && (key == "i" || key == "/") {
            mode = .type
            panel.makeFirstResponder(input)
            render()
            return true
        }
        let arrows: [UInt16: String] = [123: "h", 124: "l", 125: "j", 126: "k"]
        let direction = arrows[event.keyCode] ?? (mode == .navigate ? key : "")
        if ["j", "k"].contains(direction) || (grid && ["h", "l"].contains(direction)) {
            if asking { return false }
            if snapshot == nil { movedDuringLoad = true }
            pending = nil
            index = moved(index, direction, grid: grid, count: grid ? 10 : results.count)
            render()
            return true
        }
        return mode == .navigate
    }

    func ask() {
        let question = input.stringValue.dropFirst().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        response?.cancel()
        display("Thinking on this Mac…")
        response = Task {
            let result = await answer(question)
            if !Task.isCancelled { display(result) }
        }
    }

    func display(_ text: String) {
        body.subviews = []
        let scroll = NSTextView.scrollableTextView()
        scroll.frame = body.bounds
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        if let view = scroll.documentView as? NSTextView {
            view.drawsBackground = false
            view.isEditable = false
            view.isSelectable = true
            view.font = .systemFont(ofSize: 17)
            view.string = text
        }
        body.addSubview(scroll)
    }

    @objc func clicked(_ sender: NSButton) { select(sender.tag) }

    func select(_ position: Int) {
        if grid { execute(.desk(position + 1)) }
        else if results.indices.contains(position) { execute(results[position]) }
    }

    func execute(_ target: Target) {
        guard let data = snapshot else { pending = target; return }
        dismiss()
        let token = generation
        let worker = Task.detached { await data.actions.perform(target) }
        action = worker
        Task {
            let error = await worker.value
            guard token == generation else { return }
            action = nil
            if let error = error { show(error) }
        }
    }

    func button(_ title: String, _ position: Int, _ frame: NSRect) -> NSButton {
        let b = ResultButton(frame: frame)
        b.title = title
        b.target = self
        b.action = #selector(clicked(_:))
        b.tag = position
        b.isBordered = false
        b.font = .systemFont(ofSize: 15, weight: .medium)
        b.lineBreakMode = .byTruncatingTail
        b.wantsLayer = true
        body.addSubview(b)
        b.layer?.cornerRadius = grid ? 14 : 9
        b.layer?.cornerCurve = .continuous
        b.effectiveAppearance.performAsCurrentDrawingAppearance {
            if position == index {
                b.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.16).cgColor
                b.layer?.borderWidth = 2
                b.layer?.borderColor = NSColor.controlAccentColor.cgColor
            } else if grid {
                b.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.06).cgColor
            }
        }
        return b
    }

    func resultRow(_ target: Target, at position: Int, row: Int) {
        let name, action: String
        let image: NSImage?
        switch target {
        case .desk(let n):
            name = "Desktop \(n)"
            action = "Go"
            image = NSImage(systemSymbolName: "\(n).square.fill", accessibilityDescription: nil)
        case .program(let program):
            name = program.name
            action = "Open"
            image = NSWorkspace.shared.icon(forFile: program.url.path)
        case .window(let window):
            name = window.title.isEmpty ? window.app : "\(window.app)  ·  \(window.title)"
            let state = (window.minimized ? " · minimized" : "") + (window.hidden ? " · hidden" : "")
            action = "Focus · Desktop \(window.space)\(state)"
            image = snapshot?.icons[window.pid] ?? NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil)
        }

        let b = button("", position, NSRect(x: 3, y: 212 - row * 42, width: 744, height: 39))
        b.toolTip = "\(action)   \(name)"
        b.setAccessibilityLabel("\(action), \(name)")
        let icon = NSImageView(frame: NSRect(x: 11, y: 6, width: 27, height: 27))
        icon.image = image
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.contentTintColor = image?.isTemplate == true ? .controlAccentColor : nil
        b.addSubview(icon)

        let detail = NSTextField(labelWithString: action)
        detail.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        detail.textColor = .secondaryLabelColor
        detail.sizeToFit()
        detail.setFrameOrigin(NSPoint(x: b.bounds.width - detail.frame.width - 14,
                                      y: floor((b.bounds.height - detail.frame.height) / 2)))
        b.addSubview(detail)
        let title = NSTextField(labelWithString: name)
        title.font = .systemFont(ofSize: 15, weight: .medium)
        title.lineBreakMode = .byTruncatingTail
        title.maximumNumberOfLines = 1
        title.frame = NSRect(x: 48, y: 10, width: detail.frame.minX - 60, height: 20)
        b.addSubview(title)
    }

    func render() {
        body.subviews = []
        badge.stringValue = mode == .type ? "Search" : "Navigate"
        hint.stringValue = mode == .type
            ? "↑ ↓ Select     Return Open     Esc Clear / Navigate"
            : "h j k l Move     1–9 / 0 Jump     Return Open     i / Search     Esc Close"
        if snapshot == nil { hint.stringValue = "Loading desktops and apps…" }
        else if snapshot?.windows == nil || snapshot?.current == nil {
            hint.stringValue = "yabai unavailable or incomplete · App search still works · Esc Navigate"
        }
        if !message.isEmpty { hint.stringValue = message }
        if asking { display("Press Return to ask Apple’s on-device model. Esc cancels."); return }
        if grid {
            for i in 0..<10 {
                let frame = NSRect(x: (i % 5) * 150 + 3, y: (1 - i / 5) * 126 + 3,
                                   width: 144, height: 120)
                let number = i == 9 ? "10  (0)" : "\(i + 1)"
                let current = snapshot?.current == i + 1 ? "  ✓ Now" : ""
                let windows = (snapshot?.windows ?? []).filter { $0.space == i + 1 }
                let groups = Dictionary(grouping: windows, by: { $0.app })
                let extra = groups.count > 3 ? " +\(groups.count - 3)" : ""
                let b = button("", i, frame)
                let caption = number + current + extra
                b.setAccessibilityLabel("Desktop " + caption)
                let heading = NSTextField(labelWithString: caption)
                heading.font = .boldSystemFont(ofSize: 16)
                heading.alignment = .center
                heading.frame = NSRect(x: 4, y: 82, width: 136, height: 23)
                b.addSubview(heading)
                b.toolTip = windows.map { $0.app }.joined(separator: ", ")
                for (slot, name) in groups.keys.sorted().prefix(3).enumerated() {
                    guard let group = groups[name], let first = group.first else { continue }
                    let x = 54 + (slot * 2 - min(3, groups.count) + 1) * 22
                    let icon = NSImageView(frame: NSRect(x: x, y: 35, width: 36, height: 36))
                    icon.image = snapshot?.icons[first.pid]
                    b.addSubview(icon)
                    if group.count > 1 {
                        let count = NSTextField(labelWithString: "×\(group.count)")
                        count.alignment = .center
                        count.frame = NSRect(x: x, y: 12, width: 38, height: 18)
                        b.addSubview(count)
                    }
                }
            }
        } else {
            if results.isEmpty { display(searching ? "Searching…" : "No matches") }
            let start = index / 6 * 6
            for i in results.indices.dropFirst(start).prefix(6) {
                resultRow(results[i], at: i, row: i - start)
            }
        }
    }
}

@main
struct TenDesks {
    @MainActor static func main() {
        let app = NSApplication.shared
        let launcher = Launcher()
        app.delegate = launcher
        withExtendedLifetime(launcher) { app.run() }
    }
}
