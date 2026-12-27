import Cocoa
import FoundationModels

struct Entry {
  let app: String
  let url: URL
  let window: Window?
  let destination: Int?
  var label: String {
    if let w = window { return "Space \(w.space)" }
    if let n = destination { return "Open → \(n)" }
    return "Open"
  }
  var detail: String {
    guard let w = window else {
      return url.path.hasPrefix("/System/") ? "Built-in application" : "Application"
    }
    return (w.minimized ? "Minimized · " : w.hidden ? "Hidden · " : "")
      + (w.title.isEmpty ? "Open window" : w.title)
  }
  func score(_ query: String) -> Int {
    let name = app.lowercased()
    if query.isEmpty { return window == nil ? 2 : 0 }
    if name == query { return 0 }
    if name.hasPrefix(query) { return 1 }
    if name.split(separator: " ").contains(where: { $0.hasPrefix(query) }) { return 2 }
    if name.contains(query) { return 3 }
    if let w = window, w.matches(query) { return 4 }
    if let n = destination, query == String(n) { return 5 }
    guard query.count > 1 else { return 100 }
    var rest = name[...]
    for c in query {
      guard let i = rest.firstIndex(of: c) else { return 100 }
      rest = rest[rest.index(after: i)...]
    }
    return 6
  }
}

func searchEntries(_ all: [Entry], _ input: String) -> [Entry] {
  let q = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
  return all.map { ($0, $0.score(q)) }.filter { $0.1 < 100 }.sorted { $0.1 < $1.1 }.map { $0.0 }
}

func routes() -> [String: Int] {
  let path = NSHomeDirectory() + "/.config/yabai/yabairc"
  guard let config = try? String(contentsOfFile: path, encoding: .utf8) else { return [:] }
  var result = [String: Int]()
  for line in config.components(separatedBy: "\n")
  where line.hasPrefix("yabai -m rule --add label=bipin-desk-") {
    guard let left = line.range(of: "'app=^("), let right = line.range(of: ")$'"),
      left.upperBound < right.lowerBound,
      let n = Int(line.components(separatedBy: " space=").last ?? "")
    else { continue }
    for name in line[left.upperBound..<right.lowerBound].split(separator: "|") {
      result[String(name)] = n
    }
  }
  return result
}

func catalog() -> [Entry] {
  var entries = [Entry]()
  var seen = Set<String>()
  let map = routes()
  let processes = NSWorkspace.shared.runningApplications
  for w in windows() {
    guard let process = processes.first(where: { $0.processIdentifier == w.pid }),
      let url = process.bundleURL
    else { continue }
    seen.insert(process.bundleIdentifier ?? url.path)
    entries.append(Entry(app: w.app, url: url, window: w, destination: w.space))
  }
  var apps = [Entry]()
  func scan(_ folder: URL, depth: Int) {
    let files =
      (try? FileManager.default.contentsOfDirectory(
        at: folder, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
        options: .skipsHiddenFiles)) ?? []
    for url in files {
      if url.pathExtension == "app" {
        guard let b = Bundle(url: url.resolvingSymlinksInPath()), let id = b.bundleIdentifier,
          b.executableURL != nil,
          b.object(forInfoDictionaryKey: "LSBackgroundOnly") as? Bool != true,
          seen.insert(id).inserted
        else { continue }
        let name = url.deletingPathExtension().lastPathComponent
        apps.append(Entry(app: name, url: url, window: nil, destination: map[name]))
      } else if depth > 0,
        let v = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
        v.isDirectory == true && v.isSymbolicLink != true
      {
        scan(url, depth: depth - 1)
      }
    }
  }
  for path in [
    "/System/Cryptexes/App/System/Applications", "/System/Applications", "/Applications",
    NSHomeDirectory() + "/Applications", "/System/Library/CoreServices/Applications",
  ] {
    scan(URL(fileURLWithPath: path), depth: 2)
  }
  if !seen.contains("com.apple.finder") {
    apps.append(
      Entry(
        app: "Finder", url: URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"),
        window: nil, destination: map["Finder"]))
  }
  return entries
    + apps.sorted { $0.app.localizedCaseInsensitiveCompare($1.app) == .orderedAscending }
}

func openEntry(_ item: Entry, finished: @escaping (Bool) -> Void) {
  if let w = item.window {
    finished(selectWindow(w))
    return
  }
  if let match = windows().first(where: {
    NSRunningApplication(processIdentifier: pid_t($0.pid))?.bundleURL == item.url
  }) {
    finished(selectWindow(match))
    return
  }
  if let n = item.destination, let data = yabai("query", "--spaces", "index", "--space"),
    let info = try? JSONDecoder().decode([String: Int].self, from: data), info["index"] != n
  {
    _ = yabai("space", "--focus", String(n))
  }
  let options = NSWorkspace.OpenConfiguration()
  options.createsNewApplicationInstance = false
  options.activates = true
  NSWorkspace.shared.openApplication(at: item.url, configuration: options) { app, error in
    DispatchQueue.main.async { finished(app != nil && error == nil) }
  }
}

@MainActor func answer(_ question: String) async -> String {
  guard SystemLanguageModel.default.isAvailable else {
    return "Apple’s on-device model is unavailable."
  }
  do {
    let session = LanguageModelSession(
      instructions:
        "Answer the user's question briefly and clearly. You have no live data, tools or system access."
    )
    return try await session.respond(to: question).content
  } catch { return "Could not answer locally. Try a shorter or different question." }
}
