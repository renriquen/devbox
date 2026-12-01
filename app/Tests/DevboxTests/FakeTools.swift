import Foundation
@testable import Devbox

// Fakes and temp folders for the tests of the tools, the key and the
// exe.dev client. Every path a test uses is under a fresh temp folder:
// nothing here reads or writes the real home folder, its .ssh, the real
// Application Support, the ssh agent, or the network. Real ssh-keygen is
// used only to make and fingerprint keys inside the temp folder.

/// A fresh folder under the system's temp folder, removed by `remove()`.
struct TempFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "devbox-test-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func remove() { try? FileManager.default.removeItem(at: url) }

    /// Places all inside this folder: the fakes for ssh and ssh-keyscan,
    /// real ssh-keygen, a home of its own, and a support folder whose path
    /// holds a space, as the real one does. Neither home nor support is
    /// made here.
    func places(ssh: URL, keyscan: URL) -> Places {
        Places(ssh: ssh, sshKeygen: URL(filePath: "/usr/bin/ssh-keygen"), sshKeyscan: keyscan,
               home: url.appending(path: "home", directoryHint: .isDirectory),
               support: url.appending(path: "Application Support/devbox", directoryHint: .isDirectory))
    }
}

/// One call a fake tool was given.
struct FakeCall {
    var arguments: [String]
    var stdin: String
    /// SSH_AUTH_SOCK as the tool saw it; nil when it was not set.
    var agent: String?
}

/// A stand-in for ssh or ssh-keyscan: a small shell script written into
/// the temp folder at run time. It records each call's arguments, stdin
/// and SSH_AUTH_SOCK, and answers call n from the reply the test set for
/// it (stdout, stderr, exit status, and an optional pause first). A call
/// with no reply set prints nothing and exits 0. It connects to nothing.
struct FakeTool {
    let tool: URL
    private let state: URL

    init(named name: String, in folder: URL) throws {
        state = folder.appending(path: "\(name)-state", directoryHint: .isDirectory)
        let fm = FileManager.default
        try fm.createDirectory(at: state.appending(path: "calls"), withIntermediateDirectories: true)
        try fm.createDirectory(at: state.appending(path: "replies"), withIntermediateDirectories: true)
        try fm.createDirectory(at: folder.appending(path: "bin"), withIntermediateDirectories: true)
        tool = folder.appending(path: "bin/\(name)")
        let script = """
            #!/bin/sh
            d='\(state.path)'
            n=$(( $(/bin/cat "$d/count" 2>/dev/null || echo 0) + 1 ))
            echo "$n" > "$d/count"
            printf '%s\\0' "$@" > "$d/calls/$n.args"
            /bin/cat > "$d/calls/$n.stdin"
            if [ -n "${SSH_AUTH_SOCK+x}" ]; then printf '%s' "$SSH_AUTH_SOCK" > "$d/calls/$n.agent"; fi
            r="$d/replies/$n"
            if [ -f "$r.pause" ]; then /bin/sleep "$(/bin/cat "$r.pause")"; fi
            if [ -f "$r.out" ]; then /bin/cat "$r.out"; fi
            if [ -f "$r.err" ]; then /bin/cat "$r.err" >&2; fi
            if [ -f "$r.status" ]; then exit "$(/bin/cat "$r.status")"; fi
            exit 0

            """
        try script.write(to: tool, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
    }

    /// Sets the reply to call `n` (counted from 1).
    func reply(_ n: Int, stdout: String = "", stderr: String = "", status: Int32 = 0, pauseSeconds: Int? = nil) throws {
        let r = state.appending(path: "replies/\(n)")
        try stdout.write(to: r.appendingPathExtension("out"), atomically: true, encoding: .utf8)
        try stderr.write(to: r.appendingPathExtension("err"), atomically: true, encoding: .utf8)
        try "\(status)".write(to: r.appendingPathExtension("status"), atomically: true, encoding: .utf8)
        if let pauseSeconds {
            try "\(pauseSeconds)".write(to: r.appendingPathExtension("pause"), atomically: true, encoding: .utf8)
        }
    }

    /// Every call so far, in order.
    func calls() throws -> [FakeCall] {
        guard let count = try? String(contentsOf: state.appending(path: "count"), encoding: .utf8),
              let n = Int(count.trimmingCharacters(in: .whitespacesAndNewlines)) else { return [] }
        return try (1...n).map { i in
            let c = state.appending(path: "calls/\(i)")
            let raw = try String(contentsOf: c.appendingPathExtension("args"), encoding: .utf8)
            var arguments = raw.components(separatedBy: "\0")
            if arguments.last == "" { arguments.removeLast() }
            let stdin = try String(contentsOf: c.appendingPathExtension("stdin"), encoding: .utf8)
            let agent = try? String(contentsOf: c.appendingPathExtension("agent"), encoding: .utf8)
            return FakeCall(arguments: arguments, stdin: stdin, agent: agent)
        }
    }
}

/// The permission bits of a file or folder.
func modeOf(_ url: URL) throws -> Int {
    (try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int ?? -1) & 0o777
}

/// Runs real ssh-keygen with `arguments` in the temp folder; fails the
/// test's call when it fails.
@discardableResult
func keygen(_ arguments: [String], stdin: Data? = Data()) async throws -> ToolResult {
    let result = try await ToolRunner().run(URL(filePath: "/usr/bin/ssh-keygen"), arguments, stdin: stdin, timeout: .seconds(30))
    guard result.status == 0 else { throw KeyError.toolFailed(tool: "ssh-keygen", detail: result.stderrText) }
    return result
}
