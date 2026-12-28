import Foundation

struct Window: Decodable {
    let id, pid, space: Int
    let app, title: String
    let hidden, minimized: Bool

    enum CodingKeys: String, CodingKey {
        case id, pid, space, app, title
        case hidden = "is-hidden", minimized = "is-minimized"
    }
}

struct Program {
    let name, identifier: String
    let url: URL
}

enum Target {
    case desk(Int), window(Window), program(Program)

    var terms: [String] {
        switch self {
        case .desk(let n): return ["Desktop \(n)", "\(n)", n == 10 ? "0" : "\(n)"]
        case .window(let w): return [w.app, w.title, "\(w.app) \(w.title)"]
        case .program(let p): return [p.name]
        }
    }
}

func rank(_ text: String, _ query: String) -> Int {
    let value = text.lowercased()
    let key = query.lowercased()
    if value == key { return 3 }
    if value.hasPrefix(key) { return 2 }
    var rest = value[...]
    for character in key {
        guard let index = rest.firstIndex(of: character) else { return 0 }
        rest = rest[rest.index(after: index)...]
    }
    return 1
}

func search(_ query: String, windows: [Window], programs: [Program]) -> [Target] {
    var seen = Set<String>()
    let apps = programs.filter { seen.insert($0.identifier).inserted }
    let all = (1...10).map(Target.desk) + windows.map(Target.window) + apps.map(Target.program)
    var groups = [[Target]](repeating: [], count: 4)
    for item in all {
        if Task.isCancelled { return [] }
        let score = item.terms.map { rank($0, query) }.max() ?? 0
        groups[score].append(item)
    }
    return groups[3] + groups[2] + groups[1]
}

enum Mode {
    case type, navigate
    mutating func escape(_ text: inout String) -> Bool {
        if self == .navigate { return true }
        if text.isEmpty { self = .navigate } else { text = "" }
        return false
    }
    func jump(_ key: String) -> Int? {
        guard self == .navigate, key.count == 1, let n = Int(key) else { return nil }
        return n == 0 ? 10 : n
    }
}

func moved(_ index: Int, _ key: String, grid: Bool, count: Int) -> Int {
    let width = grid ? 5 : 1
    switch key {
    case "j" where index + width < count: return index + width
    case "k" where index >= width: return index - width
    case "h" where index % width > 0: return index - 1
    case "l" where index % width < width - 1 && index + 1 < count: return index + 1
    default: return index
    }
}

// Match only the literal grammar used by the ten named rules. Never evaluate shell or app regex.
func routes(_ source: String) -> [String: Int] {
    let pattern = #"^yabai -m rule --add label=bipin-desk-[a-z-]+ 'app=\^\(([A-Za-z0-9 .|+-]+)\)\$' 'role=\^AXWindow\$' 'subrole=\^AXStandardWindow\$' space=(10|[1-9])$"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return [:] }
    var result = [String: Int]()
    for line in source.components(separatedBy: .newlines) {
        let s = line as NSString
        guard let match = regex.firstMatch(in: line, range: NSRange(location: 0, length: s.length)),
              let desk = Int(s.substring(with: match.range(at: 2))) else { continue }
        for name in s.substring(with: match.range(at: 1)).split(separator: "|") {
            result[name.lowercased()] = desk
        }
    }
    return result
}

protocol Desktops {
    func windows() -> [Window]?
    func go(_ number: Int) -> Bool
    func focus(_ window: Window) -> Bool
}

protocol Applications {
    func running(_ program: Program) -> Set<Int>
    func unhide(_ pid: Int)
    func open(_ program: Program) async -> Bool
}

struct Actions {
    let desks: Desktops
    let apps: Applications
    let assignments: [String: Int]

    func perform(_ target: Target) async -> String? {
        guard !Task.isCancelled else { return nil }
        switch target {
        case .desk(let n):
            return desks.go(n) ? nil : "Desktop unavailable. Check yabai and Space numbers."
        case .window(let selected):
            guard let live = desks.windows()?.first(where: {
                $0.id == selected.id && $0.pid == selected.pid && $0.app == selected.app
            }) else { return "Window gone or yabai unavailable. Choose again." }
            return reveal(live)
        case .program(let app):
            let windows = desks.windows()
            let pids = apps.running(app)
            guard !Task.isCancelled else { return nil }
            if let live = windows?.first(where: { pids.contains($0.pid) }) {
                return reveal(live)
            }
            if windows != nil, pids.isEmpty, let desk = assignments[app.name.lowercased()],
               !desks.go(desk) { return "Could not switch to desktop \(desk). Launch cancelled." }
            // A second opener may have won while we queried or switched desktops.
            guard !Task.isCancelled else { return nil }
            let latest = apps.running(app)
            if windows != nil, !latest.isEmpty,
               let live = desks.windows()?.first(where: { latest.contains($0.pid) }) {
                return reveal(live)
            }
            guard !Task.isCancelled else { return nil }
            return await apps.open(app) ? nil : "macOS could not open this application."
        }
    }

    private func reveal(_ window: Window) -> String? {
        guard !Task.isCancelled else { return nil }
        var target = window
        if window.hidden {
            apps.unhide(window.pid)
            guard let restored = desks.windows()?.first(where: {
                $0.id == window.id && $0.pid == window.pid && $0.app == window.app
            }) else { return "Window disappeared while restoring its app." }
            target = restored
        }
        guard !Task.isCancelled else { return nil }
        return desks.focus(target) ? nil : "Focus failed. Check yabai or select another window."
    }
}
