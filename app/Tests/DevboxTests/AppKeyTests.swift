import Foundation
import Testing
@testable import Devbox

// The app's key, made by real ssh-keygen inside a temp folder that stands
// in for the home and support folders: both places, their modes, reuse,
// half a pair, and never overwriting.

private func keyPlaces() throws -> (TempFolder, Places) {
    let temp = try TempFolder()
    let places = temp.places(ssh: URL(filePath: "/nowhere/ssh"), keyscan: URL(filePath: "/nowhere/ssh-keyscan"))
    try FileManager.default.createDirectory(at: places.home, withIntermediateDirectories: true)
    return (temp, places)
}

@Test func keyIsMadeInTheAppFolderOwnerOnly() async throws {
    let (temp, places) = try keyPlaces()
    defer { temp.remove() }
    #expect(!FileManager.default.fileExists(atPath: places.support.path))
    let key = try await AppKeys(places: places).makeOrReuse(at: .appFolder)
    #expect(key.privateKey == places.support.appending(path: "keys/devbox_ed25519"))
    #expect(try modeOf(places.support) == 0o700)
    #expect(try modeOf(places.support.appending(path: "keys")) == 0o700)
    #expect(try modeOf(key.privateKey) == 0o600)
    #expect(key.publicKeyLine.hasPrefix("ssh-ed25519 "))
    #expect(key.publicKeyLine.hasSuffix(" devbox"))
    // The fingerprint is the one ssh-keygen gives for the .pub file.
    let listed = try await keygen(["-l", "-E", "sha256", "-f", key.publicKey.path], stdin: nil)
    #expect(key.fingerprint.hasPrefix("SHA256:"))
    #expect(listed.stdoutText.contains(key.fingerprint))
    // Nothing went to the stand-in home.
    #expect(try FileManager.default.contentsOfDirectory(atPath: places.home.path).isEmpty)
}

@Test func keyIsMadeInSSHFolderCreatedOwnerOnlyWhenMissing() async throws {
    let (temp, places) = try keyPlaces()
    defer { temp.remove() }
    let key = try await AppKeys(places: places).makeOrReuse(at: .sshFolder)
    #expect(key.privateKey == places.home.appending(path: ".ssh/devbox_ed25519"))
    #expect(try modeOf(places.home.appending(path: ".ssh")) == 0o700)
    #expect(try modeOf(key.privateKey) == 0o600)
    #expect(!FileManager.default.fileExists(atPath: places.support.path))
}

@Test func anExistingSSHFolderKeepsItsMode() async throws {
    let (temp, places) = try keyPlaces()
    defer { temp.remove() }
    let ssh = places.home.appending(path: ".ssh")
    try FileManager.default.createDirectory(at: ssh, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o755])
    _ = try await AppKeys(places: places).makeOrReuse(at: .sshFolder)
    #expect(try modeOf(ssh) == 0o755)
}

@Test func anExistingKeyIsReusedAndNotRewritten() async throws {
    let (temp, places) = try keyPlaces()
    defer { temp.remove() }
    let keys = AppKeys(places: places)
    let first = try await keys.makeOrReuse(at: .appFolder)
    let privateBytes = try Data(contentsOf: first.privateKey), publicBytes = try Data(contentsOf: first.publicKey)
    let second = try await keys.makeOrReuse(at: .appFolder)
    #expect(second == first)
    #expect(try Data(contentsOf: first.privateKey) == privateBytes)
    #expect(try Data(contentsOf: first.publicKey) == publicBytes)
    #expect(try await keys.existing(at: .appFolder) == first)
    #expect(try await keys.existing(at: .sshFolder) == nil)
}

@Test func halfAPairFailsAndIsLeftAlone() async throws {
    let (temp, places) = try keyPlaces()
    defer { temp.remove() }
    let keys = AppKeys(places: places)
    let key = try await keys.makeOrReuse(at: .appFolder)
    let privateBytes = try Data(contentsOf: key.privateKey), publicBytes = try Data(contentsOf: key.publicKey)
    let aside = temp.url.appending(path: "aside.pub")

    try FileManager.default.moveItem(at: key.publicKey, to: aside)
    await #expect(throws: KeyError.onlyPrivateHalf(key.privateKey)) { try await keys.makeOrReuse(at: .appFolder) }
    #expect(try Data(contentsOf: key.privateKey) == privateBytes)
    #expect(!FileManager.default.fileExists(atPath: key.publicKey.path))

    try FileManager.default.moveItem(at: aside, to: key.publicKey)
    try FileManager.default.moveItem(at: key.privateKey, to: temp.url.appending(path: "aside"))
    await #expect(throws: KeyError.onlyPublicHalf(key.publicKey)) { try await keys.makeOrReuse(at: .appFolder) }
    #expect(try Data(contentsOf: key.publicKey) == publicBytes)
    #expect(!FileManager.default.fileExists(atPath: key.privateKey.path))
}

@Test func aPrivateKeyOthersCanReadIsRefusedNotRepaired() async throws {
    let (temp, places) = try keyPlaces()
    defer { temp.remove() }
    let keys = AppKeys(places: places)
    let key = try await keys.makeOrReuse(at: .appFolder)
    try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: key.privateKey.path)
    await #expect(throws: KeyError.privateKeyOpen(key.privateKey)) { try await keys.makeOrReuse(at: .appFolder) }
    #expect(try modeOf(key.privateKey) == 0o644)
}

@Test func halvesOfTwoKeysAreRefused() async throws {
    let (temp, places) = try keyPlaces()
    defer { temp.remove() }
    let keys = AppKeys(places: places)
    let key = try await keys.makeOrReuse(at: .appFolder)
    let other = temp.url.appending(path: "other")
    try await keygen(["-q", "-t", "ed25519", "-N", "", "-C", "devbox", "-f", other.path])
    let otherPublic = try Data(contentsOf: other.appendingPathExtension("pub"))
    try otherPublic.write(to: key.publicKey)
    await #expect(throws: KeyError.halvesDoNotMatch(key.privateKey)) { try await keys.makeOrReuse(at: .appFolder) }
    #expect(try Data(contentsOf: key.publicKey) == otherPublic)
}

@Test func aMissingHomeIsReportedNotMade() async throws {
    let (temp, places) = try keyPlaces()
    defer { temp.remove() }
    try FileManager.default.removeItem(at: places.home)
    await #expect(throws: KeyError.homeMissing(places.home)) { try await AppKeys(places: places).makeOrReuse(at: .sshFolder) }
    #expect(!FileManager.default.fileExists(atPath: places.home.path))
}
