import Foundation

/// Reads and writes the one save file without ever destroying it.
///
/// A save that won't decode is set aside, never overwritten, and the copy from the last good
/// launch is used instead. A save that can't be read at all is left alone until it can.
struct SaveFile<Contents: Codable> {
    enum Loaded {
        /// Nothing saved yet: a new player.
        case none
        case good(Contents)
        /// The save was damaged; this is how things were at the last good launch.
        case fromBackup(Contents)
        /// The save was damaged and there was no usable copy. The damaged file is kept.
        case damaged
        /// The file is there but can't be opened just now. Don't write over it.
        case unreadable
    }

    let folder: URL
    var main: URL { folder.appendingPathComponent("player_data.json") }
    var backup: URL { folder.appendingPathComponent("player_data.backup.json") }

    private var files: FileManager { .default }

    func load(now: Date = .now) -> Loaded {
        guard files.fileExists(atPath: main.path) else {
            return read(backup).map(Loaded.fromBackup) ?? .none
        }
        guard let data = try? Data(contentsOf: main) else { return .unreadable }
        if let contents = try? JSONDecoder().decode(Contents.self, from: data) {
            try? data.write(to: backup, options: .atomic)
            return .good(contents)
        }
        let aside = folder.appendingPathComponent("player_data.damaged-\(Int(now.timeIntervalSince1970)).json")
        do { try files.moveItem(at: main, to: aside) } catch { return .unreadable }
        return read(backup).map(Loaded.fromBackup) ?? .damaged
    }

    func save(_ contents: Contents) throws {
        try JSONEncoder().encode(contents).write(to: main, options: .atomic)
    }

    /// Keeps a copy of the save as it is now, once. Used before an upgrade changes it.
    func keepCopy(named name: String) {
        let copy = folder.appendingPathComponent(name)
        guard !files.fileExists(atPath: copy.path) else { return }
        try? files.copyItem(at: main, to: copy)
    }

    private func read(_ url: URL) -> Contents? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Contents.self, from: $0) }
    }
}
