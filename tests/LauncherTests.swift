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
        var text = "hjkl"
        precondition(mode.jump("0") == nil && !mode.escape(&text))
        precondition(text.isEmpty && !mode.escape(&text))
        precondition(mode.jump("0") == 10 && mode.escape(&text))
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
