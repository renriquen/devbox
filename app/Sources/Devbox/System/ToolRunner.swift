import Darwin
import Foundation
import Synchronization

/// What a tool left when it ended: its exit status and everything it
/// wrote. A tool ended by a signal has status 128 plus the signal's
/// number, as a shell reports it.
nonisolated struct ToolResult: Sendable, Equatable {
    var status: Int32
    var stdout: Data
    var stderr: Data

    var stdoutText: String { String(decoding: stdout, as: UTF8.self) }
    var stderrText: String { String(decoding: stderr, as: UTF8.self) }
}

/// Why a tool gave no result.
nonisolated enum ToolError: Error, Equatable, Sendable {
    /// The tool did not start: it is missing or cannot be run.
    case couldNotStart(tool: String, reason: String)
    /// The tool ran past its time and was ended.
    case timedOut(tool: String, after: Duration)
}

/// Runs a tool: an executable and its arguments, never a shell. The child
/// runs off the main actor in a session of its own, with no terminal, so
/// it can never stop to ask for a password. Both its pipes are read while
/// it runs, so a large output never stalls it. Stdin is the given bytes,
/// or nothing (`/dev/null`). A tool still running at its timeout is ended,
/// and so is one whose task is cancelled: the whole session gets SIGKILL,
/// children included, and the call throws (`ToolError.timedOut`, or
/// `CancellationError`). The child gets only stdin, stdout and stderr of
/// this process's open files.
nonisolated struct ToolRunner: Sendable {
    init() {}

    /// Runs `tool` with `arguments`. `environment` nil passes this
    /// process's own. Throws `ToolError` or `CancellationError`; a tool
    /// that runs and fails is a result with its status, not an error.
    @concurrent
    func run(_ tool: URL, _ arguments: [String], stdin input: Data? = nil,
             environment: [String: String]? = nil, timeout: Duration) async throws -> ToolResult {
        try Task.checkCancellation()
        let child = try Child(tool: tool, arguments: arguments, environment: environment, hasInput: input != nil)
        child.start(input: input)
        let timer = Task {
            try? await Task.sleep(for: timeout)
            if !Task.isCancelled { child.end(.expired) }
        }
        let ending = await withTaskCancellationHandler {
            await child.ending()
        } onCancel: {
            child.end(.cancelled)
        }
        timer.cancel()
        switch ending.endedBy {
        case .cancelled: throw CancellationError()
        case .expired: throw ToolError.timedOut(tool: tool.lastPathComponent, after: timeout)
        case nil: return ToolResult(status: ending.status, stdout: ending.stdout, stderr: ending.stderr)
        }
    }
}

/// One spawned child, its pipes and its end. The child is reaped only
/// after both pipes close, so until then its pid still names it and its
/// session, and a kill never reaches a process that is not ours.
private nonisolated final class Child: Sendable {
    enum EndedBy: Sendable { case expired, cancelled }

    struct Ending: Sendable {
        var status: Int32 = 0
        var stdout = Data()
        var stderr = Data()
        var endedBy: EndedBy?
    }

    private struct State: Sendable {
        var ending = Ending()
        var reaped = false
    }

    let pid: pid_t
    private let inputFD: Int32?
    private let outputFD: Int32
    private let errorFD: Int32
    private let state = Mutex(State())
    private let done = DispatchGroup()

    init(tool: URL, arguments: [String], environment: [String: String]?, hasInput: Bool) throws {
        var inPipe: [Int32] = [-1, -1], outPipe: [Int32] = [-1, -1], errPipe: [Int32] = [-1, -1]
        func closeAll() { for fd in inPipe + outPipe + errPipe where fd >= 0 { close(fd) } }
        guard (!hasInput || pipe(&inPipe) == 0), pipe(&outPipe) == 0, pipe(&errPipe) == 0 else {
            let reason = String(cString: strerror(errno))
            closeAll()
            throw ToolError.couldNotStart(tool: tool.lastPathComponent, reason: reason)
        }
        // Our ends never pass to another child, ours or anyone's.
        for fd in inPipe + outPipe + errPipe where fd >= 0 { _ = fcntl(fd, F_SETFD, FD_CLOEXEC) }
        // A child that ends early turns a write into EPIPE, not SIGPIPE.
        if hasInput { _ = fcntl(inPipe[1], F_SETNOSIGPIPE, 1) }

        var actions: posix_spawn_file_actions_t? = nil
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        if hasInput {
            posix_spawn_file_actions_adddup2(&actions, inPipe[0], STDIN_FILENO)
        } else {
            posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
        }
        posix_spawn_file_actions_adddup2(&actions, outPipe[1], STDOUT_FILENO)
        posix_spawn_file_actions_adddup2(&actions, errPipe[1], STDERR_FILENO)

        var attributes: posix_spawnattr_t? = nil
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        // Only stdin, stdout and stderr are inherited; a new session, so no
        // terminal and one group to signal; signals as a fresh process has them.
        let flags = POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSID | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK
        posix_spawnattr_setflags(&attributes, Int16(flags))
        var all = sigset_t(), none = sigset_t()
        sigfillset(&all)
        sigemptyset(&none)
        posix_spawnattr_setsigdefault(&attributes, &all)
        posix_spawnattr_setsigmask(&attributes, &none)

        let argv = ([tool.path] + arguments).map { strdup($0) } + [nil]
        defer { for p in argv { free(p) } }
        let env = environment.map { $0.map { strdup("\($0.key)=\($0.value)") } + [nil] }
        defer { for p in env ?? [] { free(p) } }

        var pid: pid_t = 0
        let spawned = env.map { e in posix_spawn(&pid, tool.path, &actions, &attributes, argv, e) }
            ?? posix_spawn(&pid, tool.path, &actions, &attributes, argv, environ)
        // The child's ends are the child's now (or nobody's).
        for fd in [inPipe[0], outPipe[1], errPipe[1]] where fd >= 0 { close(fd) }
        guard spawned == 0 else {
            for fd in [inPipe[1], outPipe[0], errPipe[0]] where fd >= 0 { close(fd) }
            throw ToolError.couldNotStart(tool: tool.lastPathComponent, reason: String(cString: strerror(spawned)))
        }
        self.pid = pid
        inputFD = hasInput ? inPipe[1] : nil
        outputFD = outPipe[0]
        errorFD = errPipe[0]
    }

    /// Starts the threads that feed stdin, drain both pipes and wait for
    /// the child to end. They run on GCD, not on the main actor or the
    /// task pool, since each blocks.
    func start(input: Data?) {
        let queue = DispatchQueue.global(qos: .userInitiated)
        if let inputFD {
            queue.async { Self.write(input ?? Data(), to: inputFD) }
        }
        for (fd, isOutput) in [(outputFD, true), (errorFD, false)] {
            done.enter()
            queue.async { [self] in
                let data = Self.readAll(fd)
                state.withLock { if isOutput { $0.ending.stdout = data } else { $0.ending.stderr = data } }
                done.leave()
            }
        }
        done.enter()
        queue.async { [self] in
            // Waits for the end without reaping, so the pid stays ours.
            var info = siginfo_t()
            while waitid(P_PID, id_t(pid), &info, WEXITED | WNOWAIT) == -1 && errno == EINTR {}
            done.leave()
        }
    }

    /// Waits for the child to end and both pipes to close, then reaps it.
    func ending() async -> Ending {
        await withCheckedContinuation { (resumed: CheckedContinuation<Ending, Never>) in
            done.notify(queue: .global(qos: .userInitiated)) { [self] in
                resumed.resume(returning: reap())
            }
        }
    }

    /// Ends the child and everything it started, unless it is already
    /// reaped. The first reason given is the one kept.
    func end(_ reason: EndedBy) {
        state.withLock {
            guard !$0.reaped else { return }
            if $0.ending.endedBy == nil { $0.ending.endedBy = reason }
            kill(-pid, SIGKILL)
        }
    }

    private func reap() -> Ending {
        state.withLock {
            if !$0.reaped {
                var status: Int32 = 0
                while waitpid(pid, &status, 0) == -1 && errno == EINTR {}
                let signal = status & 0x7f
                $0.ending.status = signal == 0 ? (status >> 8) & 0xff : 128 + signal
                $0.reaped = true
            }
            return $0.ending
        }
    }

    private static func write(_ data: Data, to fd: Int32) {
        data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            var offset = 0
            while offset < bytes.count {
                let n = Darwin.write(fd, bytes.baseAddress! + offset, bytes.count - offset)
                if n > 0 { offset += n } else if n == -1 && errno == EINTR { continue } else { break }
            }
        }
        close(fd)
    }

    private static func readAll(_ fd: Int32) -> Data {
        var data = Data()
        let chunk = 64 * 1024
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: chunk, alignment: 1)
        defer { buffer.deallocate(); close(fd) }
        while true {
            let n = read(fd, buffer, chunk)
            if n > 0 { data.append(buffer.assumingMemoryBound(to: UInt8.self), count: n) }
            else if n == -1 && errno == EINTR { continue }
            else { break }
        }
        return data
    }
}
