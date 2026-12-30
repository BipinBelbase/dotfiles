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
    let panel = Panel(contentRect: NSRect(origin: .zero, size: DesktopTileLayout.panelSize),
                      styleMask: [.borderless], backing: .buffered, defer: false)
    let input = NSTextField(frame: DesktopTileLayout.searchFrame)
    let badge = NSTextField(labelWithString: "")
    let hint = NSTextField(labelWithString: "")
    let body = NSView(frame: DesktopTileLayout.bodyFrame)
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
    var askedWithTab = false
    var askedClaude = false
    var asking: Bool { askedWithTab || input.stringValue.hasPrefix("?") }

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
        // A layer radius leaves the blurred backdrop square, so mask the whole window.
        let radius: CGFloat = 22
        let mask = NSImage(size: NSSize(width: radius * 2 + 1, height: radius * 2 + 1), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        mask.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        mask.resizingMode = .stretch
        surface.maskImage = mask
        panel.contentView = surface

        let icon = NSImageView(frame: DesktopTileLayout.searchIconFrame)
        icon.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.contentTintColor = .secondaryLabelColor
        surface.addSubview(icon)
        for y in [CGFloat(374), 45] {
            let line = NSBox(frame: NSRect(x: 0, y: y, width: DesktopTileLayout.panelSize.width, height: 1))
            line.boxType = .separator
            surface.addSubview(line)
        }
        input.focusRingType = .none
        input.isBordered = false
        input.placeholderString = "Search apps, windows or desktops    ·    Tab Ask AI    ·    ⇧Tab Claude"
        input.font = .systemFont(ofSize: 21)
        input.isBezeled = false
        input.drawsBackground = false
        input.delegate = self
        badge.frame = DesktopTileLayout.modeFrame
        badge.alignment = .right
        badge.font = .systemFont(ofSize: 13, weight: .semibold)
        badge.textColor = .secondaryLabelColor
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 13)
        hint.lineBreakMode = .byTruncatingTail
        hint.frame = DesktopTileLayout.hintFrame
        for view in [input, badge, hint, body] { panel.contentView?.addSubview(view) }
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handle(event) == true ? nil : event
        }
        show()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel.isVisible { cancel() } else { show() }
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

    // Closing without a target hands focus back to the app that was in front.
    func cancel() {
        dismiss()
        NSApp.hide(nil)
    }

    func show(_ notice: String = "") {
        generation += 1
        let token = generation
        action?.cancel()
        action = nil
        movedDuringLoad = false
        message = notice
        input.stringValue = ""
        askedWithTab = false
        askedClaude = false
        mode = .type
        index = 0
        render()
        if let rect = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: rect.midX - panel.frame.width / 2, y: rect.midY - panel.frame.height / 2))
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
        askedWithTab = false
        askedClaude = false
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
            cancel()
            return true
        }
        if event.keyCode == 48, question(input.stringValue) != nil {
            askedWithTab = true
            askedClaude = event.modifierFlags.contains(.shift)
            if mode == .navigate { resumeTyping() }
            ask()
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
            resumeTyping()
            render()
            return true
        }
        let arrows: [UInt16: String] = [123: "h", 124: "l", 125: "j", 126: "k"]
        let wasTyping = mode == .type
        let direction = arrows[event.keyCode]
            ?? (asking ? nil : mode.direction(key, shift: event.modifierFlags.contains(.shift))) ?? ""
        if wasTyping, mode == .navigate {
            panel.makeFirstResponder(nil)
            render()
        }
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

    func resumeTyping() {
        mode = .type
        panel.makeFirstResponder(input)
        input.currentEditor()?.selectedRange = NSRange(location: input.stringValue.utf16.count, length: 0)
    }

    func ask() {
        guard let question = question(input.stringValue) else { return }
        // A search still running must not draw over the answer or open a result.
        queryRevision += 1
        ranking?.cancel()
        searching = false
        submitWhenReady = false
        response?.cancel()
        let useClaude = askedClaude
        badge.stringValue = useClaude ? "Ask Claude" : "Ask AI"
        hint.stringValue = (useClaude ? "Claude Sonnet, online" : "Apple AI on this Mac")
            + "     Edit text to search again     Esc Close"
        display(useClaude ? "Asking Claude…" : "Thinking on this Mac…")
        response = Task {
            let result = useClaude ? await Claude().answer(question) : await answer(question)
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
        b.layer?.cornerRadius = grid ? 16 : 10
        b.layer?.cornerCurve = .continuous
        b.effectiveAppearance.performAsCurrentDrawingAppearance {
            if position == index {
                b.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.16).cgColor
                b.layer?.borderWidth = 2
                b.layer?.borderColor = NSColor.controlAccentColor.cgColor
            } else if grid {
                b.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.055).cgColor
                b.layer?.borderWidth = 1
                b.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.65).cgColor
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

        let b = button("", position, DesktopTileLayout.result(row))
        b.toolTip = "\(action)   \(name)"
        b.setAccessibilityLabel("\(action), \(name)")
        let icon = NSImageView(frame: NSRect(x: 12, y: 7, width: 32, height: 32))
        icon.image = image
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.contentTintColor = image?.isTemplate == true ? .controlAccentColor : nil
        icon.setAccessibilityElement(false)
        b.addSubview(icon)

        let detail = NSTextField(labelWithString: action)
        detail.font = .systemFont(ofSize: 12, weight: .medium)
        detail.textColor = .secondaryLabelColor
        detail.lineBreakMode = .byTruncatingTail
        detail.maximumNumberOfLines = 1
        detail.alignment = .right
        detail.sizeToFit()
        let detailWidth = min(detail.frame.width, 300)
        detail.frame = NSRect(x: b.bounds.width - detailWidth - 14, y: 14,
                              width: detailWidth, height: 18)
        detail.setAccessibilityElement(false)
        b.addSubview(detail)
        let title = NSTextField(labelWithString: name)
        title.font = .systemFont(ofSize: 15, weight: .medium)
        title.lineBreakMode = .byTruncatingTail
        title.maximumNumberOfLines = 1
        title.frame = NSRect(x: 56, y: 13, width: detail.frame.minX - 68, height: 20)
        title.setAccessibilityElement(false)
        b.addSubview(title)
    }

    func tileLabel(_ text: String, frame: CGRect, font: NSFont,
                   color: NSColor = .secondaryLabelColor,
                   alignment: NSTextAlignment = .center) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.frame = frame
        label.font = font
        label.textColor = color
        label.alignment = alignment
        label.maximumNumberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        label.setAccessibilityElement(false)
        return label
    }

    func desktopTile(_ position: Int) {
        let number = position + 1
        let current = snapshot?.current == number
        let content = DesktopTileContent(windows: snapshot?.windows?.filter { $0.space == number } ?? [])
        let b = button("", position, DesktopTileLayout.tile(position))
        let heading = number == 10 ? "10 (0)" : "\(number)"
        b.addSubview(tileLabel(heading, frame: DesktopTileLayout.numberFrame,
                               font: .monospacedDigitSystemFont(ofSize: 19, weight: .semibold),
                               color: .labelColor, alignment: .left))
        if current {
            b.addSubview(tileLabel("✓ Current", frame: DesktopTileLayout.currentFrame,
                                   font: .systemFont(ofSize: 11, weight: .semibold),
                                   color: .controlAccentColor, alignment: .right))
        }

        let status: String
        if snapshot == nil { status = "Loading…" }
        else if snapshot?.windows == nil { status = "Unavailable" }
        else { status = content.summary }
        if content.visible.isEmpty {
            b.addSubview(tileLabel(status, frame: DesktopTileLayout.emptyFrame,
                                   font: .systemFont(ofSize: 14, weight: .medium)))
        } else {
            let frames = DesktopTileLayout.icons(content.visible.count)
            for (group, frame) in zip(content.visible, frames) {
                let image = group.windows.lazy.compactMap { self.snapshot?.icons[$0.pid] }.first
                    ?? NSImage(systemSymbolName: "app", accessibilityDescription: nil)
                let icon = NSImageView(frame: frame)
                icon.image = image
                icon.imageScaling = .scaleProportionallyUpOrDown
                icon.contentTintColor = image?.isTemplate == true ? .secondaryLabelColor : nil
                icon.setAccessibilityElement(false)
                b.addSubview(icon)
                if group.windows.count > 1 {
                    b.addSubview(tileLabel("×\(group.windows.count)", frame: DesktopTileLayout.count(under: frame),
                                           font: .monospacedDigitSystemFont(ofSize: 12, weight: .medium)))
                }
            }
            b.addSubview(tileLabel(status, frame: DesktopTileLayout.summaryFrame,
                                   font: .systemFont(ofSize: 11, weight: .medium)))
        }

        let context = ["Desktop \(number)", current ? "current" : nil,
                       position == index ? "selected" : nil, status,
                       content.details.isEmpty ? nil : content.details].compactMap { $0 }
        b.setAccessibilityLabel(context.joined(separator: ", "))
        b.toolTip = context.joined(separator: " · ")
    }

    func render() {
        body.subviews = []
        badge.stringValue = mode == .type ? "Search" : "Navigate"
        hint.stringValue = mode == .type
            ? "↑ ↓ or ⇧ H J K L Select     Return Open     Tab Ask AI     ⇧Tab Claude     Esc Close"
            : "h j k l Move     1–9 / 0 Jump     Return Open     i / Search     Esc Close"
        if snapshot == nil { hint.stringValue = "Loading desktops and apps…" }
        else if snapshot?.windows == nil || snapshot?.current == nil {
            hint.stringValue = "yabai unavailable or incomplete · App search still works · Esc Close"
        }
        if !message.isEmpty { hint.stringValue = message }
        if asking { display("Press Return to ask Apple’s on-device model. Esc closes."); return }
        if grid {
            for i in 0..<10 { desktopTile(i) }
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
