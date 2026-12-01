import Darwin
import Foundation

/// Folders and files only their owner may read: the app's support folder,
/// its key folders, its known hosts and its record.
nonisolated enum OwnerOnlyFiles {
    /// Makes `folder` (and any missing folder above it) with owner-only
    /// access. A folder that already exists is left as it is, its mode
    /// included.
    static func ensureFolder(_ folder: URL) throws {
        var isFolder: ObjCBool = false
        if FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder) {
            guard isFolder.boolValue else { throw CocoaError(.fileWriteFileExists, userInfo: [NSFilePathErrorKey: folder.path]) }
            return
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
    }

    /// Writes `data` to `file` whole, readable only by its owner from the
    /// first byte: a new file made with mode 600 beside it, then renamed
    /// over it. Its folder is made with `ensureFolder` if missing.
    static func write(_ data: Data, to file: URL) throws {
        let folder = file.deletingLastPathComponent()
        try ensureFolder(folder)
        let temp = folder.appending(path: ".\(file.lastPathComponent).\(UUID().uuidString)")
        let fd = open(temp.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw posixError(temp) }
        var failed = false
        data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            var offset = 0
            while offset < bytes.count {
                let n = Darwin.write(fd, bytes.baseAddress! + offset, bytes.count - offset)
                if n > 0 { offset += n } else if n == -1 && errno == EINTR { continue } else { failed = true; break }
            }
        }
        if !failed && fsync(fd) != 0 { failed = true }
        let error = failed ? posixError(temp) : nil
        close(fd)
        if let error {
            unlink(temp.path)
            throw error
        }
        guard rename(temp.path, file.path) == 0 else {
            let error = posixError(file)
            unlink(temp.path)
            throw error
        }
    }

    private static func posixError(_ file: URL) -> Error {
        NSError(domain: NSPOSIXErrorDomain, code: Int(errno), userInfo: [NSFilePathErrorKey: file.path])
    }
}
