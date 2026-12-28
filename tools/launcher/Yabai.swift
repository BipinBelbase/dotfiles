import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

struct Yabai: Desktops {
    private struct Space: Decodable { let index: Int }

    let executable: URL
    let timeout: TimeInterval

    init(executable: URL = URL(fileURLWithPath: "/opt/homebrew/bin/yabai"), timeout: TimeInterval = 1) {
        self.executable = executable
        self.timeout = timeout
    }

    // Both pipe EOF and process exit must arrive by the same deadline.
    // A hung child or an inherited writer must never trap the caller in readToEnd.
    private func run(_ arguments: String...) -> Data? {
        guard !Task.isCancelled else { return nil }
        let task = Process()
        let pipe = Pipe()
        let exited = DispatchSemaphore(value: 0)
        task.terminationHandler = { _ in exited.signal() }
        task.executableURL = executable
        task.arguments = ["-m"] + arguments
        task.standardInput = FileHandle.nullDevice
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return nil }
        let reader = pipe.fileHandleForReading
        defer {
            try? reader.close()
            if task.isRunning { task.terminate() }
        }
        let deadline = DispatchTime.now() + timeout
        var output = Data()
        var fd = pollfd(fd: reader.fileDescriptor, events: Int16(POLLIN), revents: 0)
        while !Task.isCancelled {
            let now = DispatchTime.now()
            guard now < deadline else { return nil }
            let ms = Int32(clamping: (deadline.uptimeNanoseconds - now.uptimeNanoseconds) / 1_000_000)
            let ready = poll(&fd, 1, ms)
            if ready < 0 && errno == EINTR { continue }
            guard ready > 0 else { return nil }
            let chunk = reader.availableData
            if chunk.isEmpty {
                guard exited.wait(timeout: deadline) == .success,
                      task.terminationStatus == 0 else { return nil }
                return output
            }
            output.append(chunk)
        }
        return nil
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
