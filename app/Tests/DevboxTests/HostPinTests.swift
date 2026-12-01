import Foundation
import Testing
@testable import Devbox

// Pinning exe.dev's host key, with a fake ssh-keyscan that prints a key the
// test made: a match writes exactly that line, a mismatch writes nothing.

private func pinFixture() throws -> (TempFolder, Places, FakeTool) {
    let temp = try TempFolder()
    let keyscan = try FakeTool(named: "ssh-keyscan", in: temp.url)
    return (temp, temp.places(ssh: URL(filePath: "/nowhere/ssh"), keyscan: keyscan.tool), keyscan)
}

@Test func theDefaultExpectedFingerprintIsThePublishedOne() {
    #expect(HostPin.publishedFingerprint == "SHA256:JJOP/lwiBGOMilfONPWZCXUrfK154cnJFXcqlsi6lPo")
    #expect(HostPin(places: Places.standard).expectedFingerprint == HostPin.publishedFingerprint)
}

@Test func aMatchingHostKeyIsWrittenOwnerOnly() async throws {
    let (temp, places, keyscan) = try pinFixture()
    defer { temp.remove() }
    let host = try await TestHostKey.make(in: temp.url)
    try keyscan.reply(1, stdout: "# exe.dev:22 SSH-2.0-test\n" + host.keyscanLine)
    let pin = HostPin(places: places, expectedFingerprint: host.fingerprint)
    #expect(!pin.isPinned)
    #expect(try await pin.pin() == host.fingerprint)
    #expect(try keyscan.calls().map(\.arguments) == [["-T", "10", "-t", "rsa", "exe.dev"]])
    #expect(try String(contentsOf: places.knownHosts, encoding: .utf8) == host.keyscanLine)
    #expect(try modeOf(places.knownHosts) == 0o600)
    #expect(pin.isPinned)
}

@Test func aMismatchedHostKeyWritesNothing() async throws {
    let (temp, places, keyscan) = try pinFixture()
    defer { temp.remove() }
    let host = try await TestHostKey.make(in: temp.url)
    try keyscan.reply(1, stdout: host.keyscanLine)
    let pin = HostPin(places: places)
    await #expect(throws: ExeDevError.hostKeyNotPublished(found: host.fingerprint)) { try await pin.pin() }
    #expect(!FileManager.default.fileExists(atPath: places.knownHosts.path))
    #expect(!pin.isPinned)

    // A known-hosts file already there is left as it was.
    let before = "sample-01.example ssh-ed25519 \(host.body)\n"
    try OwnerOnlyFiles.write(Data(before.utf8), to: places.knownHosts)
    try keyscan.reply(2, stdout: host.keyscanLine)
    await #expect(throws: ExeDevError.hostKeyNotPublished(found: host.fingerprint)) { try await pin.pin() }
    #expect(try String(contentsOf: places.knownHosts, encoding: .utf8) == before)
}

@Test func pinningReplacesAnOldExeDevLineAndKeepsMachines() async throws {
    let (temp, places, keyscan) = try pinFixture()
    defer { temp.remove() }
    let old = try await TestHostKey.make(in: temp.url, name: "old")
    let host = try await TestHostKey.make(in: temp.url)
    let machine = "sample-01.example ssh-rsa \(old.body)"
    try OwnerOnlyFiles.write(Data("exe.dev ssh-rsa \(old.body)\n\(machine)\n".utf8), to: places.knownHosts)
    try keyscan.reply(1, stdout: host.keyscanLine)
    _ = try await HostPin(places: places, expectedFingerprint: host.fingerprint).pin()
    #expect(try String(contentsOf: places.knownHosts, encoding: .utf8) == machine + "\n" + host.keyscanLine)
}

@Test func noKeyscanReplyIsUnreachable() async throws {
    let (temp, places, keyscan) = try pinFixture()
    defer { temp.remove() }
    try keyscan.reply(1, stderr: "connect timed out\n", status: 1)
    await #expect(throws: ExeDevError.unreachable(detail: "connect timed out")) {
        try await HostPin(places: places).pin()
    }
    #expect(!FileManager.default.fileExists(atPath: places.knownHosts.path))
}
