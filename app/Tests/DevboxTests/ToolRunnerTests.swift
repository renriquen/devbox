import Darwin
import Foundation
import Testing
@testable import Devbox

// The tool runner, with the system's own sh, cat and sleep as the tools:
// large output on both pipes, stdin delivered, the timeout, a cancelled
// task ending its child, and a tool that cannot start.

private let sh = URL(filePath: "/bin/sh")

@Test func runnerDrainsLargeOutputOnBothPipes() async throws {
    // Stderr is written first and in full: a runner that read only stdout
    // until it closed would stall here.
    let bytes = 2_000_000
    let result = try await ToolRunner().run(sh, ["-c", "head -c \(bytes) /dev/zero >&2; head -c \(bytes) /dev/zero"],
                                            timeout: .seconds(30))
    #expect(result.status == 0)
    #expect(result.stdout.count == bytes)
    #expect(result.stderr.count == bytes)
}

@Test func runnerDeliversStdinWhileDrainingStdout() async throws {
    let input = Data(repeating: UInt8(ascii: "x"), count: 1_000_000) + Data("end".utf8)
    let result = try await ToolRunner().run(URL(filePath: "/bin/cat"), [], stdin: input, timeout: .seconds(30))
    #expect(result.status == 0)
    #expect(result.stdout == input)
}

@Test func runnerGivesAToolWithNoStdinAnEmptyOne() async throws {
    let result = try await ToolRunner().run(URL(filePath: "/bin/cat"), [], timeout: .seconds(10))
    #expect(result.status == 0)
    #expect(result.stdout.isEmpty)
}

@Test func runnerReportsExitStatusAndPassesArgumentsWhole() async throws {
    let result = try await ToolRunner().run(sh, ["-c", "printf '%s|' \"$@\"; exit 3", "sh", "a b", "", "$HOME;x"],
                                            timeout: .seconds(10))
    #expect(result.status == 3)
    #expect(result.stdoutText == "a b||$HOME;x|")
}

@Test func runnerEndsAToolPastItsTimeoutChildrenIncluded() async throws {
    // The shell forks sleep, which holds the pipes: only ending the whole
    // session lets the call return.
    let start = ContinuousClock.now
    await #expect(throws: ToolError.timedOut(tool: "sh", after: .milliseconds(300))) {
        try await ToolRunner().run(sh, ["-c", "sleep 30; true"], timeout: .milliseconds(300))
    }
    #expect(ContinuousClock.now - start < .seconds(10))
}

@Test func runnerEndsTheToolWhenItsTaskIsCancelled() async throws {
    let temp = try TempFolder()
    defer { temp.remove() }
    let pidFile = temp.url.appending(path: "pid")
    let task = Task {
        try await ToolRunner().run(sh, ["-c", "echo $$ > \"$1\"; exec sleep 30", "sh", pidFile.path], timeout: .seconds(60))
    }
    var pid: pid_t?
    for _ in 0..<250 {
        if let text = try? String(contentsOf: pidFile, encoding: .utf8), let n = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines)) {
            pid = n
            break
        }
        try await Task.sleep(for: .milliseconds(20))
    }
    let started = try #require(pid, "the tool never wrote its pid")
    let start = ContinuousClock.now
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(ContinuousClock.now - start < .seconds(10))
    // Ended and reaped: the pid names no process now.
    #expect(kill(started, 0) == -1 && errno == ESRCH)
}

@Test func runnerReportsAToolThatCannotStart() async throws {
    let temp = try TempFolder()
    defer { temp.remove() }
    await #expect(throws: ToolError.self) {
        try await ToolRunner().run(temp.url.appending(path: "no-such-tool"), [], timeout: .seconds(5))
    }
}
