import Foundation
import Testing
@testable import Devbox

// The exe.dev client against a fake ssh: what it sends (the isolation on
// every app-key command, none on "add it for me") and how it reads the
// replies. Machine names and hosts are invented (`sample-01`, `.example`).

/// Checks one recorded ssh call for the app's isolation: every option
/// paired with its value and placed before the destination, and no agent
/// socket passed on. Returns the arguments after the destination.
@discardableResult
private func expectIsolated(_ call: FakeCall, _ f: ExeDevFixture, destination: String,
                            hostKeys: ExeDevClient.HostKeys,
                            sourceLocation: SourceLocation = #_sourceLocation) -> [String] {
    let args = call.arguments
    guard let at = args.firstIndex(of: destination) else {
        Issue.record("no destination \(destination) in \(args)", sourceLocation: sourceLocation)
        return []
    }
    let options = Array(args[..<at])
    func paired(_ flag: String, _ value: String) -> Bool {
        zip(options, options.dropFirst()).contains { $0 == flag && $1 == value }
    }
    var wanted = [("-F", "none"), ("-i", f.key.privateKey.path)]
    wanted += ["IdentitiesOnly=yes", "IdentityAgent=none", "BatchMode=yes",
               "UserKnownHostsFile=\"\(f.places.knownHosts.path)\"", "GlobalKnownHostsFile=/dev/null",
               "ConnectTimeout=15", "UpdateHostKeys=no"].map { ("-o", $0) }
    switch hostKeys {
    case .pinned:
        wanted += [("-o", "StrictHostKeyChecking=yes"), ("-o", "HostKeyAlgorithms=rsa-sha2-512,rsa-sha2-256")]
        #expect(!options.contains("StrictHostKeyChecking=accept-new"), sourceLocation: sourceLocation)
    case .firstUse:
        wanted += [("-o", "StrictHostKeyChecking=accept-new")]
        #expect(!options.contains { $0.hasPrefix("HostKeyAlgorithms=") }, sourceLocation: sourceLocation)
        #expect(options.last == "--", sourceLocation: sourceLocation)
    }
    for (flag, value) in wanted {
        #expect(paired(flag, value), "\(flag) \(value) missing before \(destination) in \(args)", sourceLocation: sourceLocation)
    }
    #expect(call.agent == nil, "SSH_AUTH_SOCK was passed on", sourceLocation: sourceLocation)
    return Array(args[(at + 1)...])
}

@Test func everyAppKeyCommandIsIsolated() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    let client = f.client
    try f.ssh.reply(1, stdout: f.whoamiReply())
    try f.ssh.reply(2, stdout: listReply(["sample-01"]))
    try f.ssh.reply(3, stdout: listReply(["sample-01"]))            // before, unnamed
    try f.ssh.reply(4, stdout: "created\n")                         // new
    try f.ssh.reply(5, stdout: listReply(["sample-01", "sample-02"])) // after
    try f.ssh.reply(6, stdout: "{}\n")                               // new, named
    try f.ssh.reply(7, stdout: listReply(["sample-01", "sample-02", "sample-03"]))
    try f.ssh.reply(8)                                               // reach

    _ = try await client.whoami()
    _ = try await client.machines()
    _ = try await client.createMachine(NewMachine())
    _ = try await client.createMachine(NewMachine(name: "sample-03"))
    try await client.reach("sample-03.example")

    let calls = try f.ssh.calls()
    #expect(calls.count == 8)
    let commands = calls.prefix(7).map { expectIsolated($0, f, destination: "exe.dev", hostKeys: .pinned) }
    #expect(commands == [["whoami", "--json"], ["ls", "--json"], ["ls", "--json"], ["new", "--json"],
                         ["ls", "--json"], ["new", "--json", "--name=sample-03"], ["ls", "--json"]])
    #expect(expectIsolated(calls[7], f, destination: "sample-03.example", hostKeys: .firstUse) == ["true"])
}

@Test func addItForMeUsesThePersonsOwnSetup() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try await f.client.addKeyToAccount()
    let call = try #require(try f.ssh.calls().first)
    #expect(call.arguments == ["-o", "BatchMode=yes", "exe.dev", "ssh-key", "add", "--json"])
    #expect(call.stdin == f.key.publicKeyLine + "\n")
    #expect(call.agent == "/nowhere/agent.sock")
}

@Test func addItForMeKeepsTheServicesError() async throws {
    let f = try await ExeDevFixture.make(pinned: false)
    defer { f.remove() }
    try f.ssh.reply(1, stdout: #"{"error":"key already added"}"# + "\n", status: 1)
    await #expect(throws: ExeDevError.service(message: "key already added")) { try await f.client.addKeyToAccount() }
}

@Test func whoamiReturnsTheAccountWhenSignedInWithTheAppsKey() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try f.ssh.reply(1, stdout: f.whoamiReply())
    let account = try await f.client.whoami()
    #expect(account.email == "account-name")
    #expect(account.regionDisplay == "Region A")
    #expect(account.keys.count == 2)
    #expect(account.currentKey?.fingerprint == f.key.fingerprint)
    #expect(account.currentKey?.publicKey == f.appPublicKey)
}

@Test func whoamiFailsWhenTheCurrentKeyIsNotTheAppsKey() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try f.ssh.reply(1, stdout: f.whoamiReply(currentIsApp: false))
    await #expect(throws: ExeDevError.signedInWithAnotherKey(current: "SHA256:other", appKey: f.key.fingerprint)) {
        try await f.client.whoami()
    }
}

@Test func whoamiTellsTheFailuresApart() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    let cases: [(stdout: String, stderr: String, status: Int32, error: ExeDevError)] = [
        ("Please complete registration by running: ssh exe.dev\n", "", 1,
         .notRegistered(message: "Please complete registration by running: ssh exe.dev")),
        ("", "Permission denied (publickey).\n", 255, .keyRefused(detail: "Permission denied (publickey).")),
        ("", "Host key verification failed.\n", 255, .hostKeyVerificationFailed(detail: "Host key verification failed.")),
        ("", "ssh: connect to host exe.dev port 22: Operation timed out\n", 255,
         .unreachable(detail: "ssh: connect to host exe.dev port 22: Operation timed out")),
        ("this is not json\n", "", 0, .unexpectedOutput(command: "whoami", status: 0, output: "this is not json\n")),
        (#"{"error":"something broke"}"#, "", 1, .service(message: "something broke")),
    ]
    for (i, c) in cases.enumerated() {
        try f.ssh.reply(i + 1, stdout: c.stdout, stderr: c.stderr, status: c.status)
        await #expect(throws: c.error) { try await f.client.whoami() }
        #expect(c.error.errorDescription?.isEmpty == false)
    }
}

@Test func nothingIsSentBeforeTheHostIsPinned() async throws {
    let f = try await ExeDevFixture.make(pinned: false)
    defer { f.remove() }
    await #expect(throws: ExeDevError.hostNotPinned) { try await f.client.whoami() }
    await #expect(throws: ExeDevError.hostNotPinned) { try await f.client.machines() }
    #expect(try f.ssh.calls().isEmpty)
}

@Test func nothingIsSentWhenTheAppKeyIsGone() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try FileManager.default.removeItem(at: f.key.privateKey)
    await #expect(throws: ExeDevError.appKeyMissing(path: f.key.privateKey.path)) { try await f.client.whoami() }
    #expect(try f.ssh.calls().isEmpty)
}

@Test func aCommandPastItsTimeoutIsStopped() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try f.ssh.reply(1, pauseSeconds: 30)
    var client = f.client
    client.commandTimeout = .milliseconds(300)
    await #expect(throws: ExeDevError.timedOut(command: "whoami")) { try await client.whoami() }
}

@Test func listReadsMachines() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try f.ssh.reply(1, stdout: listReply(["sample-01", "sample-02"]))
    try f.ssh.reply(2, stdout: #"{"vms":[]}"#)
    try f.ssh.reply(3, stdout: #"{"vms":[{"vm_name":"sample-03","status":"stopped","ssh_dest":"sample-03.example","ssh_user":"dev"}]}"#)
    let machines = try await f.client.machines()
    #expect(machines.map(\.name) == ["sample-01", "sample-02"])
    #expect(machines[0].sshDest == "sample-01.example")
    #expect(machines[0].status == "running")
    #expect(machines[0].httpsURL == "https://sample-01.example")
    #expect(try await f.client.machines().isEmpty)
    let third = try await f.client.machines()
    #expect(third == [Machine(name: "sample-03", status: "stopped", sshDest: "sample-03.example", sshUser: "dev")])
}

@Test func createSendsTheOptionsGivenAndFindsTheMachineByName() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try f.ssh.reply(1, stdout: "{}\n")
    try f.ssh.reply(2, stdout: listReply(["sample-01", "sample-02"]))
    let request = NewMachine(name: "sample-02", cpus: 4, memoryGB: 8, diskGB: 40, tags: ["web", "team-a"])
    let machine = try await f.client.createMachine(request)
    #expect(machine.name == "sample-02")
    #expect(machine.sshDest == "sample-02.example")
    let calls = try f.ssh.calls()
    #expect(calls.count == 2)
    #expect(Array(calls[0].arguments.suffix(9)) ==
            ["exe.dev", "new", "--json", "--name=sample-02", "--cpu=4", "--memory=8GB", "--disk=40GB", "--tag=web", "--tag=team-a"])
}

@Test func createWithNothingGivenLeavesItToTheService() throws {
    #expect(try NewMachine().arguments() == ["--json"])
}

@Test func invalidRequestsNeverReachSSH() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    let refused: [NewMachine] = [
        NewMachine(name: ""), NewMachine(name: "Sample"), NewMachine(name: "1sample"), NewMachine(name: "sample 01"),
        NewMachine(name: "sample;true"), NewMachine(name: "-sample"), NewMachine(name: "sample-"),
        NewMachine(name: String(repeating: "a", count: 64)), NewMachine(name: "sämple"),
        NewMachine(cpus: 0), NewMachine(memoryGB: -1), NewMachine(diskGB: 0),
        NewMachine(tags: ["web,db"]), NewMachine(tags: ["Web"]), NewMachine(tags: [""]), NewMachine(tags: ["a b"]),
    ]
    for request in refused {
        await #expect(throws: ExeDevError.self, "\(request)") { try await f.client.createMachine(request) }
        #expect(throws: ExeDevError.self) { try request.arguments() }
    }
    #expect(NewMachine.nameProblem("sample-01") == nil)
    #expect(NewMachine.nameProblem(String(repeating: "a", count: 63)) == nil)
    #expect(NewMachine.tagProblem("web,db") != nil)
    #expect(try f.ssh.calls().isEmpty)
}

@Test func createWithNoPlanKeepsTheBillingLink() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    let message = "Choose a plan to start creating VMs.\nhttps://billing.example/plans"
    try f.ssh.reply(1, stdout: #"{"error":"Choose a plan to start creating VMs.\nhttps://billing.example/plans"}"# + "\n", status: 1)
    await #expect(throws: ExeDevError.noPlan(message: message, billingLink: "https://billing.example/plans")) {
        try await f.client.createMachine(NewMachine(name: "sample-01"))
    }
    #expect(try f.ssh.calls().count == 1)
}

@Test func createKeepsTheServicesErrorEvenOnExitZero() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try f.ssh.reply(1, stdout: #"{"error":"name is taken"}"#, status: 0)
    await #expect(throws: ExeDevError.service(message: "name is taken")) {
        try await f.client.createMachine(NewMachine(name: "sample-01"))
    }
    #expect(try f.ssh.calls().count == 1)
}

@Test func createReportsANamedMachineMissingFromTheList() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try f.ssh.reply(2, stdout: listReply(["sample-01"]))
    await #expect(throws: ExeDevError.machineNotFound(name: "sample-09")) {
        try await f.client.createMachine(NewMachine(name: "sample-09"))
    }
}

@Test func aFailedListingAfterCreateSaysAMachineWasMade() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try f.ssh.reply(1, stdout: "{}\n")
    try f.ssh.reply(2, stderr: "ssh: connect to host exe.dev port 22: Connection refused\n", status: 255)
    let listing = ExeDevError.unreachable(detail: "ssh: connect to host exe.dev port 22: Connection refused")
    await #expect(throws: ExeDevError.createdButNotListed(name: "sample-02", listing: listing)) {
        try await f.client.createMachine(NewMachine(name: "sample-02"))
    }
    // Without a name: the listing before is taken, then new, then the failed one.
    try f.ssh.reply(3, stdout: listReply(["sample-01"]))
    try f.ssh.reply(5, stdout: "not json\n")
    await #expect(throws: ExeDevError.createdButNotListed(
        name: nil, listing: .unexpectedOutput(command: "ls", status: 0, output: "not json\n"))) {
        try await f.client.createMachine(NewMachine())
    }
    #expect(try f.ssh.calls().count == 5)
}

@Test func createWithoutANameFindsTheOneNewMachine() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try f.ssh.reply(1, stdout: listReply(["sample-01"]))
    try f.ssh.reply(2, stdout: "a reply that is not json\n")
    try f.ssh.reply(3, stdout: listReply(["sample-01", "sample-02"]))
    #expect(try await f.client.createMachine(NewMachine(cpus: 2)).name == "sample-02")

    // Two new ones: it cannot tell which.
    try f.ssh.reply(4, stdout: listReply(["sample-01"]))
    try f.ssh.reply(6, stdout: listReply(["sample-01", "sample-02", "sample-03"]))
    await #expect(throws: ExeDevError.machineNotIdentified(candidates: ["sample-02", "sample-03"])) {
        try await f.client.createMachine(NewMachine())
    }
    // None new.
    try f.ssh.reply(7, stdout: listReply(["sample-01"]))
    try f.ssh.reply(9, stdout: listReply(["sample-01"]))
    await #expect(throws: ExeDevError.machineNotFound(name: nil)) { try await f.client.createMachine(NewMachine()) }
}

@Test func reachTellsReachedFromNot() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    try await f.client.reach("sample-01.example")
    try f.ssh.reply(2, stderr: "Permission denied (publickey).\n", status: 255)
    await #expect(throws: ExeDevError.keyRefused(detail: "Permission denied (publickey).")) {
        try await f.client.reach("sample-01.example")
    }
    try f.ssh.reply(3, stderr: "ssh: Could not resolve hostname sample-01.example\n", status: 255)
    await #expect(throws: ExeDevError.unreachable(detail: "ssh: Could not resolve hostname sample-01.example")) {
        try await f.client.reach("sample-01.example")
    }
    try f.ssh.reply(4, stderr: "Host key verification failed.\n", status: 255)
    await #expect(throws: ExeDevError.hostKeyVerificationFailed(detail: "Host key verification failed.")) {
        try await f.client.reach("sample-01.example")
    }
    #expect(try f.ssh.calls().count == 4)
}

@Test func reachRefusesAnAddressItCannotTrust() async throws {
    let f = try await ExeDevFixture.make()
    defer { f.remove() }
    for dest in ["-oProxyCommand=true", "sample-01.example true", "", "exe.dev", "EXE.DEV.", "a@b@c", "sample_01.example"] {
        await #expect(throws: ExeDevError.self, "\(dest)") { try await f.client.reach(dest) }
    }
    #expect(try f.ssh.calls().isEmpty)
}
