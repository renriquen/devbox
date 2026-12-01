import Foundation

/// Where the app's tools and files are: the ssh tools it runs, the
/// person's home folder and the app's own support folder. Everything that
/// runs a tool or touches a file takes one, so tests point every path at a
/// temp folder and at fakes. Nothing else in the app reads the home folder
/// or names a tool's path.
nonisolated struct Places: Sendable, Equatable {
    var ssh: URL
    var sshKeygen: URL
    var sshKeyscan: URL
    var home: URL
    /// The app's own folder: its key (by default), known hosts and record.
    var support: URL

    /// The system's ssh tools, this user's home, and Application Support's
    /// `devbox` folder. Only works out the paths: it reads and creates
    /// nothing.
    static var standard: Places {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.homeDirectoryForCurrentUser.appending(path: "Library/Application Support")
        return Places(
            ssh: URL(filePath: "/usr/bin/ssh"),
            sshKeygen: URL(filePath: "/usr/bin/ssh-keygen"),
            sshKeyscan: URL(filePath: "/usr/bin/ssh-keyscan"),
            home: fm.homeDirectoryForCurrentUser,
            support: appSupport.appending(path: "devbox", directoryHint: .isDirectory)
        )
    }

    /// The known-hosts file the app's own connections use, and no other.
    var knownHosts: URL { support.appending(path: "known_hosts") }
    /// The wizard's record (`SetupRecord`).
    var record: URL { support.appending(path: "setup.json") }
}
