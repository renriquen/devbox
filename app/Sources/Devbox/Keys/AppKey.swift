import Foundation

/// Where the app's key lives, the person's choice: the app's own folder,
/// or their `~/.ssh`. Either way the file is named `devbox_ed25519`.
nonisolated enum KeyPlace: String, Codable, Sendable, CaseIterable {
    /// `<support>/keys`, made with owner-only access if missing.
    case appFolder
    /// `<home>/.ssh`, made with owner-only access only if missing; an
    /// existing one keeps its mode.
    case sshFolder

    static let fileName = "devbox_ed25519"

    func folder(in places: Places) -> URL {
        switch self {
        case .appFolder: places.support.appending(path: "keys", directoryHint: .isDirectory)
        case .sshFolder: places.home.appending(path: ".ssh", directoryHint: .isDirectory)
        }
    }

    func privateKey(in places: Places) -> URL { folder(in: places).appending(path: Self.fileName) }
    func publicKey(in places: Places) -> URL { folder(in: places).appending(path: Self.fileName + ".pub") }
}

/// The app's own SSH key, as read back from disk: where it is, its public
/// line (type, body and comment, as in the `.pub` file) and its SHA256
/// fingerprint (`SHA256:...`, as `ssh-keygen -l` prints it).
nonisolated struct AppKey: Sendable, Equatable {
    var place: KeyPlace
    var privateKey: URL
    var publicKey: URL
    var publicKeyLine: String
    var fingerprint: String
}

/// Why the app's key could not be made or read. Each has words fit to
/// show a person.
nonisolated enum KeyError: Error, Equatable, Sendable, LocalizedError {
    case onlyPrivateHalf(URL)
    case onlyPublicHalf(URL)
    /// The private file is readable by others; ssh would refuse it.
    case privateKeyOpen(URL)
    /// The two files are not one key, or the private one has a passphrase.
    case halvesDoNotMatch(URL)
    case homeMissing(URL)
    case unreadablePublicKey(URL)
    case toolFailed(tool: String, detail: String)

    var errorDescription: String? {
        switch self {
        case .onlyPrivateHalf(let url):
            "\(url.path) is there but its public half \(url.lastPathComponent).pub is not. devbox does not repair or replace key files. Move the file away, or put its public half back."
        case .onlyPublicHalf(let url):
            "\(url.path) is there but its private half is not. devbox does not repair or replace key files. Move the file away, or put its private half back."
        case .privateKeyOpen(let url):
            "\(url.path) can be read by other users, so ssh will not use it. Make it readable only by you."
        case .halvesDoNotMatch(let url):
            "The key at \(url.path) could not be read without a passphrase, or its two files are not one key. devbox needs a key with no passphrase."
        case .homeMissing(let url):
            "The home folder \(url.path) was not found."
        case .unreadablePublicKey(let url):
            "\(url.path) does not hold a public key devbox can read."
        case .toolFailed(let tool, let detail):
            "\(tool) failed: \(detail)"
        }
    }
}

/// Makes the app's key, or finds the one already made, and reads it back.
/// It never overwrites, moves or deletes a key file, and never touches ssh
/// config.
nonisolated struct AppKeys: Sendable {
    var places: Places
    var runner = ToolRunner()
    var timeout: Duration = .seconds(30)

    /// The key at `place` if both its files are there, nil if neither is.
    /// Throws when only one half is there, when the private file is open
    /// to others, or when the halves do not match.
    func existing(at place: KeyPlace) async throws -> AppKey? {
        let priv = place.privateKey(in: places), pub = place.publicKey(in: places)
        let fm = FileManager.default
        switch (fm.fileExists(atPath: priv.path), fm.fileExists(atPath: pub.path)) {
        case (false, false): return nil
        case (true, false): throw KeyError.onlyPrivateHalf(priv)
        case (false, true): throw KeyError.onlyPublicHalf(pub)
        case (true, true): return try await read(place)
        }
    }

    /// The key at `place`: the one there if there is one, else a new one
    /// made by `ssh-keygen -t ed25519` with no passphrase and the comment
    /// `devbox`. The private file is readable only by its owner.
    func makeOrReuse(at place: KeyPlace) async throws -> AppKey {
        if let key = try await existing(at: place) { return key }
        if place == .sshFolder {
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: places.home.path, isDirectory: &isFolder), isFolder.boolValue
            else { throw KeyError.homeMissing(places.home) }
        }
        try OwnerOnlyFiles.ensureFolder(place.folder(in: places))
        // Empty stdin: if a file appeared since the check above,
        // ssh-keygen's "Overwrite?" reads no answer and gives up.
        let made = try await tool(places.sshKeygen, ["-q", "-t", "ed25519", "-N", "", "-C", "devbox",
                                                     "-f", place.privateKey(in: places).path], stdin: Data())
        guard made.status == 0 else {
            throw KeyError.toolFailed(tool: "ssh-keygen", detail: Self.detail(made))
        }
        return try await read(place)
    }

    private func read(_ place: KeyPlace) async throws -> AppKey {
        let priv = place.privateKey(in: places), pub = place.publicKey(in: places)
        let mode = try FileManager.default.attributesOfItem(atPath: priv.path)[.posixPermissions] as? Int ?? 0
        guard mode & 0o077 == 0 else { throw KeyError.privateKeyOpen(priv) }

        guard let text = try? String(contentsOf: pub, encoding: .utf8),
              let line = text.split(whereSeparator: \.isNewline).first.map(String.init),
              let body = Self.typeAndBody(line)
        else { throw KeyError.unreadablePublicKey(pub) }

        // The public key the private file holds must be the one in .pub.
        let derived = try await tool(places.sshKeygen, ["-y", "-f", priv.path], stdin: Data())
        guard derived.status == 0, Self.typeAndBody(derived.stdoutText) == body else {
            throw KeyError.halvesDoNotMatch(priv)
        }

        let listed = try await tool(places.sshKeygen, ["-l", "-E", "sha256", "-f", pub.path], stdin: nil)
        guard listed.status == 0, let fingerprint = Self.fingerprint(in: listed.stdoutText) else {
            throw KeyError.toolFailed(tool: "ssh-keygen", detail: Self.detail(listed))
        }
        return AppKey(place: place, privateKey: priv, publicKey: pub, publicKeyLine: line, fingerprint: fingerprint)
    }

    private func tool(_ path: URL, _ arguments: [String], stdin: Data?) async throws -> ToolResult {
        do {
            return try await runner.run(path, arguments, stdin: stdin, timeout: timeout)
        } catch let error as ToolError {
            throw KeyError.toolFailed(tool: path.lastPathComponent, detail: "\(error)")
        }
    }

    /// "type body" from a public key line, its comment dropped.
    static func typeAndBody(_ line: String) -> String? {
        let fields = line.split(whereSeparator: \.isWhitespace)
        guard fields.count >= 2, fields[0].hasPrefix("ssh-") || fields[0].hasPrefix("ecdsa-") else { return nil }
        return "\(fields[0]) \(fields[1])"
    }

    /// The `SHA256:...` field of `ssh-keygen -l` output's first line.
    static func fingerprint(in listing: String) -> String? {
        let fields = (listing.split(whereSeparator: \.isNewline).first ?? "").split(separator: " ")
        guard fields.count >= 2, fields[1].hasPrefix("SHA256:") else { return nil }
        return String(fields[1])
    }

    static func detail(_ result: ToolResult) -> String {
        let text = (result.stderrText + result.stdoutText).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "exit status \(result.status)" : text
    }
}
