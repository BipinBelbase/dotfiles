import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

// Runs the installed Claude Code CLI in the background with web search as its only tool.
// Safe mode skips personal settings, plugins and hooks. Nothing is saved to disk.
struct Claude: Sendable {
    static let failure = "Claude did not answer. Check the internet connection, or run `claude auth login` in a terminal."
    static let arguments = [
        "-p", "--model", "sonnet", "--safe-mode", "--no-session-persistence", "--strict-mcp-config",
        "--tools", "WebSearch", "--allowedTools", "WebSearch", "--permission-mode", "dontAsk",
        "--system-prompt", """
        Answer in plain text without Markdown, in at most six short sentences. \
        Search the web only when the answer depends on current information. Write sources as plain URLs.
        """]

    var executable = URL(fileURLWithPath: "/opt/homebrew/bin/claude")
    var timeout: TimeInterval = 60

    func answer(_ question: String) async -> String {
        let worker = Task.detached { run(question) }
        return await withTaskCancellationHandler { await worker.value ?? Claude.failure } onCancel: { worker.cancel() }
    }

    private func run(_ question: String) -> String? {
        let task = Process()
        let input = Pipe(), output = Pipe()
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        task.executableURL = executable
        task.arguments = Claude.arguments
        task.environment = ["HOME": home, "USER": NSUserName(), "PATH": "/usr/bin:/bin",
                            "TMPDIR": NSTemporaryDirectory()]
        task.currentDirectoryURL = FileManager.default.temporaryDirectory
        task.standardInput = input
        task.standardOutput = output
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return nil }
        defer { if task.isRunning { task.terminate() } }
        #if canImport(Darwin)
        // A child that exits early must not kill the launcher with SIGPIPE.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        #endif
        try? input.fileHandleForWriting.write(contentsOf: Data(question.utf8))
        try? input.fileHandleForWriting.close()

        let reader = output.fileHandleForReading
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        var data = Data(), ended = false
        while !Task.isCancelled, ProcessInfo.processInfo.systemUptime < deadline {
            if ended {
                if task.isRunning { Thread.sleep(forTimeInterval: 0.02); continue }
                let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                return task.terminationStatus == 0 && !text.isEmpty ? text : nil
            }
            // Wake regularly so Esc or an edit stops the request promptly.
            var fd = pollfd(fd: reader.fileDescriptor, events: Int16(POLLIN), revents: 0)
            guard poll(&fd, 1, 100) > 0 else { continue }
            let chunk = reader.availableData
            if chunk.isEmpty { ended = true } else { data.append(chunk) }
        }
        return nil
    }
}
