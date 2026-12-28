import AppKit

struct Yabai: Desktops {
    private struct Space: Decodable { let index: Int }

    // Only called from worker tasks. Drain stdout before waiting, even for large desktops.
    private func run(_ arguments: String...) -> Data? {
        let task = Process()
        let pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/yabai")
        task.arguments = ["-m"] + arguments
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return nil }
        DispatchQueue.global().asyncAfter(deadline: .now() + 1) {
            if task.isRunning { task.terminate() }
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        return task.terminationStatus == 0 ? data : nil
    }

    func windows() -> [Window]? {
        guard let data = run("query", "--windows") else { return nil }
        return (try? JSONDecoder().decode([Window].self, from: data))?.filter {
            $0.pid != Int(getpid())
        }
    }

    func current() -> Int? {
        guard let data = run("query", "--spaces", "--space") else { return nil }
        return (try? JSONDecoder().decode(Space.self, from: data))?.index
    }

    func go(_ number: Int) -> Bool {
        if current() == number { return true }
        guard run("space", "--focus", String(number)) != nil else { return false }
        return current() == number
    }

    func focus(_ window: Window) -> Bool {
        // yabai --focus restores minimized windows as part of the same operation.
        guard run("window", "--focus", String(window.id)) != nil else { return false }
        for delay in [0.0, 0.08, 0.16] {
            Thread.sleep(forTimeInterval: delay)
            if let data = run("query", "--windows", "--window"),
               let active = try? JSONDecoder().decode(Window.self, from: data),
               active.id == window.id, active.pid == window.pid, !active.minimized,
               !active.hidden, current() == active.space { return true }
        }
        return false
    }
}

struct MacApps: Applications {
    func running(_ program: Program) -> Set<Int> {
        Set(NSRunningApplication.runningApplications(withBundleIdentifier: program.identifier)
            .map { Int($0.processIdentifier) })
    }

    func unhide(_ pid: Int) {
        NSRunningApplication(processIdentifier: pid_t(pid))?.unhide()
    }

    func open(_ program: Program) async -> Bool {
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = false
        do {
            _ = try await NSWorkspace.shared.openApplication(at: program.url, configuration: config)
            return true
        } catch { return false }
    }

    func catalog() -> [Program] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let roots = [home.appendingPathComponent("Applications"),
                     URL(fileURLWithPath: "/Applications"),
                     URL(fileURLWithPath: "/System/Applications")]
        var urls = [URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")]
        for root in roots {
            guard let files = fm.enumerator(at: root, includingPropertiesForKeys: nil,
                                            options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let url as URL in files where url.pathExtension == "app" {
                urls.append(url)
            }
        }
        return urls.compactMap { url -> Program? in
            guard let id = Bundle(url: url)?.bundleIdentifier,
                  id != Bundle.main.bundleIdentifier else { return nil }
            return Program(name: url.deletingPathExtension().lastPathComponent, identifier: id, url: url)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

struct Snapshot {
    let windows: [Window]?
    let current: Int?
    let programs: [Program]
    let actions: Actions
    let icons: [Int: NSImage]

    init() {
        let desks = Yabai()
        let apps = MacApps()
        let config = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/yabai/yabairc")
        let source = (try? String(contentsOf: config, encoding: .utf8)) ?? ""
        actions = Actions(desks: desks, apps: apps, assignments: routes(source))
        windows = desks.windows()
        current = desks.current()
        var images = [Int: NSImage]()
        for w in windows ?? [] where images[w.pid] == nil {
            images[w.pid] = NSRunningApplication(processIdentifier: pid_t(w.pid))?.icon
        }
        icons = images
        programs = apps.catalog()
    }
}
