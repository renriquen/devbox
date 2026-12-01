import Foundation
import Testing
@testable import Devbox

// The default places, worked out but never used, and the wizard's record,
// saved and loaded in a temp folder.

@Test func defaultPlacesAreTheSystemToolsAndApplicationSupport() {
    // Only compares paths: nothing is run, read or made there.
    let places = Places.standard
    #expect(places.ssh.path == "/usr/bin/ssh")
    #expect(places.sshKeygen.path == "/usr/bin/ssh-keygen")
    #expect(places.sshKeyscan.path == "/usr/bin/ssh-keyscan")
    let fm = FileManager.default
    let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    #expect(places.support.lastPathComponent == "devbox")
    #expect(places.support.deletingLastPathComponent().standardizedFileURL.path == appSupport?.standardizedFileURL.path)
    #expect(places.support.deletingLastPathComponent().lastPathComponent == "Application Support")
    #expect(places.home.standardizedFileURL.path == fm.homeDirectoryForCurrentUser.standardizedFileURL.path)
    #expect(places.knownHosts.deletingLastPathComponent().path == places.support.path)
    #expect(places.record.deletingLastPathComponent().path == places.support.path)
}

@Test func recordIsAbsentOnTheFirstRunThenSavedOwnerOnly() throws {
    let temp = try TempFolder()
    defer { temp.remove() }
    let places = temp.places(ssh: URL(filePath: "/nowhere/ssh"), keyscan: URL(filePath: "/nowhere/ssh-keyscan"))
    #expect(try SetupRecord.load(from: places) == nil)

    var record = SetupRecord(keyPlace: .sshFolder, accountName: "account-name",
                             machine: .init(name: "sample-01", sshDest: "sample-01.example"))
    try record.save(to: places)
    #expect(try SetupRecord.load(from: places) == record)
    #expect(try modeOf(places.record) == 0o600)
    #expect(try modeOf(places.support) == 0o700)

    record.machine = nil
    try record.save(to: places)
    #expect(try SetupRecord.load(from: places) == record)
    #expect(try modeOf(places.record) == 0o600)
    // Only the record is there: no temp file left beside it.
    #expect(try FileManager.default.contentsOfDirectory(atPath: places.support.path) == ["setup.json"])
}

@Test func aRecordThatDoesNotReadThrows() throws {
    let temp = try TempFolder()
    defer { temp.remove() }
    let places = temp.places(ssh: URL(filePath: "/nowhere/ssh"), keyscan: URL(filePath: "/nowhere/ssh-keyscan"))
    try OwnerOnlyFiles.write(Data("not json".utf8), to: places.record)
    #expect(throws: (any Error).self) { try SetupRecord.load(from: places) }
}
