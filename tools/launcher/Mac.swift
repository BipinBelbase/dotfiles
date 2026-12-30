import AppKit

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
            if Task.isCancelled { return [] }
            guard let files = fm.enumerator(at: root, includingPropertiesForKeys: nil,
                                            options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let url as URL in files where url.pathExtension == "app" {
                if Task.isCancelled { return [] }
                urls.append(url)
            }
        }
        return urls.compactMap { url -> Program? in
            guard !Task.isCancelled, let id = Bundle(url: url)?.bundleIdentifier,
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
            if Task.isCancelled { break }
            images[w.pid] = NSRunningApplication(processIdentifier: pid_t(w.pid))?.icon
        }
        icons = images
        programs = apps.catalog()
    }
}
