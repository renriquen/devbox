import Foundation

/// The exe.dev account a connection signed in to, from `whoami --json`.
nonisolated struct Account: Codable, Sendable, Equatable {
    /// The account's name as the service reports it (its `email` field).
    var email: String
    var region: String?
    var regionDisplay: String?
    var edge: String?
    var keys: [AccountKey]

    enum CodingKeys: String, CodingKey {
        case email, region, edge
        case regionDisplay = "region_display"
        case keys = "ssh_keys"
    }

    /// The key this connection signed in with, if the service marked one.
    var currentKey: AccountKey? { keys.first(where: \.current) }
}

/// One SSH key on the account. `publicKey` is the type and body, no
/// comment; `fingerprint` is the `SHA256:...` form.
nonisolated struct AccountKey: Codable, Sendable, Equatable {
    var publicKey: String
    var fingerprint: String
    var name: String?
    /// True for the key this connection signed in with.
    var current: Bool

    enum CodingKeys: String, CodingKey {
        case fingerprint, name, current
        case publicKey = "public_key"
    }
}

/// A machine on the account, from `ls --json`. `sshDest` is what one
/// passes to ssh to reach it; `sshUser` is there only when needed.
nonisolated struct Machine: Codable, Sendable, Equatable {
    var name: String
    var status: String
    var sshDest: String
    var sshHost: String?
    var sshUser: String?
    var httpsURL: String?
    var region: String?
    var regionDisplay: String?

    enum CodingKeys: String, CodingKey {
        case status, region
        case name = "vm_name"
        case sshDest = "ssh_dest"
        case sshHost = "ssh_host"
        case sshUser = "ssh_user"
        case httpsURL = "https_url"
        case regionDisplay = "region_display"
    }
}

/// `ls --json`'s reply: `{"vms": [...]}`.
nonisolated struct MachineList: Decodable, Sendable {
    var vms: [Machine]?
}

/// The service's error reply: `{"error": "..."}`.
nonisolated struct ServiceErrorReply: Decodable, Sendable {
    var error: String
}
