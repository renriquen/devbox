import Foundation

/// What the setup wizard remembers between launches: where the app's key
/// lives, the account's name as the service reports it, and the machine.
/// Saved as JSON at `Places.record`, readable only by its owner. No file
/// means the first run.
nonisolated struct SetupRecord: Codable, Sendable, Equatable {
    var keyPlace: KeyPlace?
    var accountName: String?
    var machine: MachineRef?

    /// A machine as the record keeps it: its name and the `ssh_dest` to
    /// reach it.
    nonisolated struct MachineRef: Codable, Sendable, Equatable {
        var name: String
        var sshDest: String
    }

    /// The saved record, or nil when there is none yet. A file that does
    /// not read as a record throws.
    static func load(from places: Places) throws -> SetupRecord? {
        let data: Data
        do {
            data = try Data(contentsOf: places.record)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
        return try JSONDecoder().decode(SetupRecord.self, from: data)
    }

    /// Saves the record whole, replacing any before it.
    func save(to places: Places) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try OwnerOnlyFiles.write(try encoder.encode(self), to: places.record)
    }
}
