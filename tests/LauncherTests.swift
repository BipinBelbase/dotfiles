import Foundation

final class Fake: Applications, Desktops {
    var live: [Window]?
    var events = [String]()
    var pids = Set<Int>()
    var afterSwitch: (() -> Void)?
    var afterUnhide: (() -> Void)?
    var focusSucceeds = true
    func running(_ program: Program) -> Set<Int> { pids }
    func windows() -> [Window]? { live }
    func go(_ number: Int) -> Bool {
        events.append("go \(number)")
        afterSwitch?()
        return live != nil
    }
    func focus(_ window: Window) -> Bool {
        events.append("focus \(window.space) \(window.minimized)")
        return focusSucceeds
    }
    func unhide(_ pid: Int) {
        events.append("unhide")
        afterUnhide?()
    }
    func open(_ program: Program) async -> Bool {
        events.append("open")
        return true
    }
}

@main
struct Checks {
    static func main() async throws {
        // Run this test binary as a stand-in for the CLI. Large JSON must not fill the pipe.
        if CommandLine.arguments[1] == "-m" {
            if CommandLine.arguments.last == "--windows" {
                let payload = "[" + String(repeating: " ", count: 512 * 1024) + "]"
                FileHandle.standardOutput.write(Data(payload.utf8))
            } else {
                try await Task.sleep(nanoseconds: 5_000_000_000)
            }
            return
        }
        let cli = URL(fileURLWithPath: CommandLine.arguments[0])
        precondition(Yabai(executable: cli, timeout: 4).windows()?.isEmpty == true)
        let started = ProcessInfo.processInfo.systemUptime
        precondition(Yabai(executable: cli, timeout: 0.2).current() == nil)
        precondition(ProcessInfo.processInfo.systemUptime - started < 3)
        let config = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
        let map = routes(config)
        precondition(map["ghostty"] == 3 && map["google chrome"] == 7 && map["music"] == 10)
        precondition(Set(map.values) == Set(1...10))
        precondition(routes("unknown\n" + config.replacingOccurrences(of: " space=", with: " ;space=")).isEmpty)
        var mode = Mode.type
        for key in ["h", "j", "k", "l"] { precondition(mode.direction(key, shift: false) == nil) }
        precondition(mode.direction("A", shift: true) == nil && mode == .type && mode.jump("0") == nil)
        for key in ["h", "j", "k", "l"] {
            mode = .type
            precondition(mode.direction(key.uppercased(), shift: true) == key && mode == .navigate)
            precondition(mode.direction(key, shift: false) == key)
        }
        precondition(mode.jump("0") == 10)
        precondition(question("what is a prime") == "what is a prime" && question("?  why ") == "why")
        precondition(question("") == nil && question(" ? ") == nil && question("?") == nil)
        func checkClaude() async throws {
            // A fake Claude echoes its input and arguments, fails, or hangs.
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            func fake(_ body: String) throws -> URL {
                let url = folder.appendingPathComponent(UUID().uuidString)
                try "#!/bin/sh\n\(body)\n".write(to: url, atomically: true, encoding: .utf8)
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
                return url
            }
            let echoed = await Claude(executable: try fake("cat; echo; echo noise >&2; echo \"$*\"")).answer("-- why?")
            precondition(echoed.hasPrefix("-- why?\n") && !echoed.contains("noise"))
            precondition(echoed.contains("--safe-mode") && echoed.contains("--tools WebSearch --"))
            let failed = await Claude(executable: try fake("echo partial; exit 1")).answer("x")
            precondition(failed == Claude.failure)
            let missing = await Claude(executable: folder.appendingPathComponent("none")).answer("x")
            precondition(missing == Claude.failure)
            let hung = ProcessInfo.processInfo.systemUptime
            let late = await Claude(executable: try fake("exec sleep 20"), timeout: 0.3).answer("x")
            precondition(late == Claude.failure)
            let hanging = Claude(executable: try fake("exec sleep 20"))
            let cancelled = Task { await hanging.answer("x") }
            try await Task.sleep(nanoseconds: 300_000_000)
            cancelled.cancel()
            _ = await cancelled.value
            precondition(ProcessInfo.processInfo.systemUptime - hung < 5)
        }
        try await checkClaude()
        precondition(moved(4, "l", grid: true, count: 10) == 4)
        precondition(moved(4, "j", grid: true, count: 10) == 9)
        precondition(moved(39, "j", grid: false, count: 40) == 39)
        precondition(rank("Zen", "zen") > rank("Zen Browser", "zen"))
        precondition(rank("Zen Browser", "zen") > rank("Zebra night", "zen"))
        let app = Program(name: "Ghostty", identifier: "test", url: URL(fileURLWithPath: "/test"))
        func window(_ id: Int, _ pid: Int = 11, _ space: Int = 7) -> Window {
            Window(id: id, pid: pid, space: space, app: "Ghostty",
                   title: String(repeating: "長", count: 500), hidden: true, minimized: true)
        }
        let many = (1...40).map { window($0) }
        precondition(search("gh", windows: [], programs: [app, app]).count == 1)
        precondition(search("長", windows: many, programs: []).count == 40)
        precondition(search("0", windows: [], programs: []).count == 1)
        // Home layout: every tile, header and result stays within the panel,
        // and larger icons cannot overlap one another or the tile labels.
        func disjoint(_ rects: [CGRect]) -> Bool {
            for i in rects.indices {
                for j in rects.indices where j > i {
                    if rects[i].intersects(rects[j]) { return false }
                }
            }
            return true
        }
        let panel = CGRect(origin: .zero, size: DesktopTileLayout.panelSize)
        let regions = [DesktopTileLayout.searchIconFrame, DesktopTileLayout.searchFrame,
                       DesktopTileLayout.modeFrame, DesktopTileLayout.bodyFrame, DesktopTileLayout.hintFrame]
        precondition(regions.allSatisfy { panel.contains($0) } && disjoint(regions))
        let body = CGRect(origin: .zero, size: DesktopTileLayout.bodyFrame.size)
        let tiles = (0..<10).map(DesktopTileLayout.tile)
        precondition(tiles.allSatisfy { body.contains($0) } && disjoint(tiles))
        precondition(tiles[0].minY > tiles[5].minY && tiles[4].maxX == body.maxX)
        precondition(tiles[5].minY == 0 && tiles[0].minX == 0)
        let rows = (0..<6).map(DesktopTileLayout.result)
        precondition(rows.allSatisfy { body.contains($0) } && disjoint(rows))
        let tile = CGRect(origin: .zero, size: DesktopTileLayout.tileSize)
        for count in [0, 1, 2, 3, 40] {
            let icons = DesktopTileLayout.icons(count)
            precondition(icons.count == min(count, 3))
            precondition(icons.allSatisfy { $0.width >= 46 && $0.width == $0.height })
            let footer = icons.isEmpty ? [DesktopTileLayout.emptyFrame]
                : [DesktopTileLayout.summaryFrame] + icons + icons.map { DesktopTileLayout.count(under: $0) }
            let regions = [DesktopTileLayout.numberFrame, DesktopTileLayout.currentFrame] + footer
            precondition(regions.allSatisfy { tile.contains($0) } && disjoint(regions))
            if let first = icons.first, let last = icons.last {
                precondition(first.minX == tile.width - last.maxX)
            }
        }
        let empty = DesktopTileContent(windows: [])
        precondition(empty.visible.isEmpty && empty.summary == "Empty" && empty.details.isEmpty)
        let one = DesktopTileContent(windows: [window(1)])
        precondition(one.visible.count == 1 && one.summary == "1 app · 1 window")
        let repeated = DesktopTileContent(windows: many)
        precondition(repeated.visible.count == 1 && repeated.visible[0].windows.count == 40)
        precondition(repeated.summary == "1 app · 40 windows")
        let distinct = (1...40).map { n in
            Window(id: n, pid: n, space: 7, app: "App \(n % 5)", title: "Window \(n)",
                   hidden: false, minimized: false)
        }
        let crowded = DesktopTileContent(windows: distinct)
        precondition(crowded.groups.count == 5 && crowded.visible.count == 3 && crowded.overflow == 2)
        precondition(crowded.summary == "+2 more · 40 windows" && crowded.details.contains("App 4 (8)"))
        let longName = String(repeating: "長", count: 500)
        let longGroup = DesktopTileContent(windows: [Window(id: 1, pid: 11, space: 1, app: longName,
                                                             title: longName, hidden: false, minimized: false)])
        precondition(longGroup.details == longName + " (1)")
        let json = #"{"id":1,"pid":11,"space":7,"app":"Ghostty","title":"Test","is-hidden":true,"is-minimized":true}"#
        let decoded = try JSONDecoder().decode(Window.self, from: Data(json.utf8))
        precondition(decoded.hidden && decoded.minimized && decoded.space == 7)
        let fake = Fake()
        let actions = Actions(desks: fake, apps: fake, assignments: map)
        _ = await actions.perform(.program(app))
        precondition(fake.events == ["open"])
        let missing = await actions.perform(.window(decoded))
        precondition(missing != nil && fake.events == ["open"])
        fake.live = []
        _ = await actions.perform(.program(app))
        precondition(fake.events == ["open", "go 3", "open"])
        fake.events = []
        fake.live = many
        let stale = await actions.perform(.window(window(1, 12)))
        precondition(stale != nil && fake.events.isEmpty)
        _ = await actions.perform(.window(window(1, 11, 2)))
        fake.pids = [11]
        _ = await actions.perform(.program(app))
        precondition(fake.events == ["unhide", "focus 7 true", "unhide", "focus 7 true"])
        fake.events = []
        fake.pids = []
        fake.live = []
        fake.afterSwitch = { fake.pids = [11]; fake.live = many }
        _ = await actions.perform(.program(app))
        precondition(fake.events == ["go 3", "unhide", "focus 7 true"])
        fake.afterSwitch = nil

        fake.events = []
        fake.focusSucceeds = false
        let failed = await actions.perform(.program(app))
        precondition(failed != nil && fake.events == ["unhide", "focus 7 true"])
        fake.events = []
        fake.afterUnhide = { fake.live = [window(1, 12)] }
        let reused = await actions.perform(.window(decoded))
        precondition(reused != nil && fake.events == ["unhide"])
        fake.afterUnhide = nil

        fake.events = []
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await actions.perform(.program(app))
        }
        _ = await cancelled.value
        precondition(fake.events.isEmpty)
        let injected = config.replacingOccurrences(of: "Ghostty|ghostty", with: "Ghostty|$(echo hi)")
        precondition(routes(injected)["ghostty"] == nil)
        print("Launcher checks passed")
    }
}
