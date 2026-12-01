import Foundation
@testable import Devbox

// The exe.dev tests' fixtures, built on the fakes in FakeTools.swift: a
// host key made for the test, a pinned client in one temp folder, and the
// replies the fake ssh gives. Machine names and hosts are invented
// (`sample-01`, `.example`); the account's name is a placeholder.

/// A host key made for a test, as ssh-keyscan would print it for exe.dev,
/// and its fingerprint.
struct TestHostKey {
    var body: String
    var fingerprint: String
    var keyscanLine: String { "exe.dev ssh-rsa \(body)\n" }

    static func make(in folder: URL, name: String = "hostkey") async throws -> TestHostKey {
        let file = folder.appending(path: name)
        try await keygen(["-q", "-t", "rsa", "-b", "2048", "-N", "", "-C", "test", "-f", file.path])
        let pub = try String(contentsOf: file.appendingPathExtension("pub"), encoding: .utf8)
        let fields = pub.split(separator: " ")
        let listed = try await keygen(["-l", "-E", "sha256", "-f", file.appendingPathExtension("pub").path], stdin: nil)
        guard let fingerprint = AppKeys.fingerprint(in: listed.stdoutText) else {
            throw KeyError.toolFailed(tool: "ssh-keygen", detail: listed.stdoutText)
        }
        return TestHostKey(body: String(fields[1]), fingerprint: fingerprint)
    }
}

/// Everything the exe.dev client's tests need, all in one temp folder: a
/// fake ssh and ssh-keyscan, the app's key made in the fake support folder,
/// and (unless asked not to) exe.dev's test host key pinned.
struct ExeDevFixture {
    let temp: TempFolder
    let places: Places
    let ssh: FakeTool
    let keyscan: FakeTool
    let key: AppKey
    /// The environment ssh is given: an agent socket that is only a name,
    /// so the tests can see whether it is passed on.
    static let environment = ["PATH": "/usr/bin:/bin", "SSH_AUTH_SOCK": "/nowhere/agent.sock"]

    static func make(pinned: Bool = true) async throws -> ExeDevFixture {
        let temp = try TempFolder()
        let ssh = try FakeTool(named: "ssh", in: temp.url)
        let keyscan = try FakeTool(named: "ssh-keyscan", in: temp.url)
        let places = temp.places(ssh: ssh.tool, keyscan: keyscan.tool)
        try FileManager.default.createDirectory(at: places.home, withIntermediateDirectories: true)
        let key = try await AppKeys(places: places).makeOrReuse(at: .appFolder)
        if pinned {
            let host = try await TestHostKey.make(in: temp.url)
            try keyscan.reply(1, stdout: host.keyscanLine)
            _ = try await HostPin(places: places, expectedFingerprint: host.fingerprint).pin()
        }
        return ExeDevFixture(temp: temp, places: places, ssh: ssh, keyscan: keyscan, key: key)
    }

    var client: ExeDevClient {
        ExeDevClient(places: places, key: key, environment: Self.environment)
    }

    /// The type and body of the app's key, as whoami lists it.
    var appPublicKey: String { AppKeys.typeAndBody(key.publicKeyLine) ?? "" }

    func whoamiReply(currentIsApp: Bool = true) -> String {
        """
        {"edge":"edge-a","email":"account-name","region":"region-a","region_display":"Region A","ssh_keys":[\
        {"public_key":"\(appPublicKey)","fingerprint":"\(key.fingerprint)","name":"devbox","current":\(currentIsApp)},\
        {"public_key":"other-key","fingerprint":"SHA256:other","name":"laptop","current":\(!currentIsApp)}]}

        """
    }

    func remove() { temp.remove() }
}

/// An `ls --json` reply listing machines of these names.
func listReply(_ names: [String]) -> String {
    let vms = names.map { n in
        #"{"vm_name":"\#(n)","status":"running","ssh_dest":"\#(n).example","ssh_host":"\#(n).example","https_url":"https://\#(n).example","region":"region-a","region_display":"Region A"}"#
    }
    return #"{"vms":[\#(vms.joined(separator: ","))]}"# + "\n"
}
