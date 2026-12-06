import CoreSpotlight
import CryptoKit
import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

// MARK: - Custom covers

/// Covers picked from Photos, kept next to the library (not inside the audio files).
/// Each unique image is stored once, so setting one cover for a whole album costs one file.
enum Covers {
    static let dir: URL = {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Covers", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    private static let lock = NSLock()
    private static var mapping: [String: String]?
    private static let indexURL = dir.appendingPathComponent("index.json", isDirectory: false)
    private static let flags = NSCache<NSString, NSNumber>()

    /// Track file name to the one image file it shows.
    private static func readTable() -> [String: String] {
        lock.lock()
        defer { lock.unlock() }
        if let mapping { return mapping }
        let loaded = (try? Data(contentsOf: indexURL))
            .flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
        mapping = loaded
        return loaded
    }

    private static func setTable(_ table: [String: String]) {
        lock.lock()
        mapping = table
        lock.unlock()
        if let data = try? JSONEncoder().encode(table) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    static func exists(_ track: URL) -> Bool {
        let key = track.lastPathComponent as NSString
        if let hit = flags.object(forKey: key) { return hit.boolValue }
        let name = readTable()[track.lastPathComponent]
        let yes = name.map { FileManager.default.fileExists(atPath: dir.appendingPathComponent($0).path) } ?? false
        flags.setObject(NSNumber(value: yes), forKey: key)
        return yes
    }

    static func image(_ track: URL, px: CGFloat) -> UIImage? {
        guard let name = readTable()[track.lastPathComponent] else { return nil }
        let file = dir.appendingPathComponent(name, isDirectory: false)
        guard let src = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, px),
        ] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options) else { return nil }
        return UIImage(cgImage: cg)
    }

    static func save(_ image: UIImage?, for tracks: [URL]) {
        guard !tracks.isEmpty else { return }
        var map = readTable()
        if let image, let data = jpegData(image) {
            let name = hash(data) + ".jpg"
            let file = dir.appendingPathComponent(name, isDirectory: false)
            if !FileManager.default.fileExists(atPath: file.path) {
                do {
                    try data.write(to: file, options: .atomic)
                } catch {
                    // Out of space: leave the old cover alone instead of claiming a new one.
                    return
                }
            }
            for t in tracks {
                map[t.lastPathComponent] = name
                flags.setObject(NSNumber(value: true), forKey: t.lastPathComponent as NSString)
            }
        } else {
            for t in tracks {
                map.removeValue(forKey: t.lastPathComponent)
                flags.setObject(NSNumber(value: false), forKey: t.lastPathComponent as NSString)
            }
        }
        setTable(map)
        cleanup()
    }

    static func forget(_ tracks: [URL]) {
        guard !tracks.isEmpty else { return }
        var map = readTable()
        for t in tracks {
            map.removeValue(forKey: t.lastPathComponent)
            flags.removeObject(forKey: t.lastPathComponent as NSString)
        }
        setTable(map)
        cleanup()
    }

    /// Deletes image files no song points at anymore.
    private static func cleanup() {
        let used = Set(readTable().values)
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        for f in files where f.hasSuffix(".jpg") && !used.contains(f) {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent(f, isDirectory: false))
        }
    }

    private static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    /// Big camera photos are shrunk (and rotated upright) before they are kept; 1600 px is plenty for any player.
    private static func jpegData(_ image: UIImage) -> Data? {
        let w = image.size.width
        let h = image.size.height
        guard w > 1, h > 1 else { return nil }
        let scale = min(1, 1600 / Swift.max(w, h))
        let size = CGSize(width: (w * scale).rounded(), height: (h * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return small.jpegData(compressionQuality: 0.9)
    }

    /// Bytes the picked covers use (Settings → Storage).
    static func diskUsage() -> Int64 {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        return files.reduce(Int64(0)) { sum, name in
            guard name.hasSuffix(".jpg") else { return sum }
            let u = dir.appendingPathComponent(name, isDirectory: false)
            return sum + Int64((try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
    }
}

// MARK: - Spotlight

/// Puts every song in iOS Search. Tapping a result opens Pulse and plays it.
@MainActor
enum Spotlight {
    static let activity = CSSearchableItemActionType

    static func update(_ tracks: [Track], index: TagIndex) {
        let items: [CSSearchableItem] = tracks.map { t in
            let m = index.meta(for: t)
            let attrs = CSSearchableItemAttributeSet(contentType: .audio)
            attrs.title = t.title
            attrs.artist = t.artist.isEmpty ? nil : t.artist
            attrs.album = m.album.isEmpty ? nil : m.album
            attrs.genre = m.genre.isEmpty ? nil : m.genre
            attrs.duration = NSNumber(value: m.duration)
            attrs.contentDescription = "Song in Pulse"
            return CSSearchableItem(uniqueIdentifier: t.url.lastPathComponent,
                                    domainIdentifier: "com.example.musicplayer.songs",
                                    attributeSet: attrs)
        }
        CSSearchableIndex.default().indexSearchableItems(items) { _ in }
    }

    static func clear() {
        CSSearchableIndex.default().deleteAllSearchableItems { _ in }
    }

    static func open(_ activity: NSUserActivity, in player: Player) {
        guard let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
              let track = player.tracks.first(where: { $0.url.lastPathComponent == id }) else { return }
        Haptic.tap()
        player.play(track)
    }
}

// MARK: - Exports

enum Exports {
    /// "3 hr, 12 min" rows, quotes escaped: opens cleanly in Numbers and Excel.
    @MainActor
    static func writeCSV(tracks: [Track], index: TagIndex, stats: ListenStats) -> URL? {
        var rows = ["Title,Artist,Album,Genre,Year,Duration,Plays,Time Listened,File Name"]
        for t in tracks {
            let m = index.meta(for: t)
            let fields = [
                t.title,
                t.artist,
                m.album,
                m.genre,
                m.year > 0 ? String(m.year) : "",
                Fmt.clock(m.duration),
                String(stats.songPlays[t.url.lastPathComponent] ?? 0),
                String(Int(stats.songs[t.url.lastPathComponent] ?? 0)),
                t.url.lastPathComponent,
            ]
            rows.append(fields.map(field).joined(separator: ","))
        }
        return write(rows.joined(separator: "\n"), name: "Pulse Songs.csv")
    }

    @MainActor
    static func writeM3U(name: String, tracks: [Track], index: TagIndex) -> URL? {
        var lines = ["#EXTM3U"]
        for t in tracks {
            let seconds = Int(index.duration(t).rounded())
            lines.append("#EXTINF:\(seconds),\(t.artist) - \(t.title)")
            lines.append(t.url.lastPathComponent)
        }
        return write(lines.joined(separator: "\n"), name: safe(name) + ".m3u")
    }

    static func writePlaylists(_ lists: [Playlist]) -> URL? {
        guard let data = try? JSONEncoder().encode(lists) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Pulse Playlists.json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    private static func write(_ text: String, name: String) -> URL? {
        guard let data = text.data(using: .utf8) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name, isDirectory: false)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    private static func field(_ text: String) -> String {
        if text.contains(",") || text.contains("\"") || text.contains("\n") {
            return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return text
    }

    private static func safe(_ text: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let clean = text.components(separatedBy: bad).joined(separator: "-")
        return clean.isEmpty ? "Playlist" : clean
    }
}

// MARK: - M3U

enum M3U {
    /// Matches each entry by file name first, then by the "Artist - Title" in #EXTINF.
    static func playlist(from text: String, name: String, tracks: [Track]) -> Playlist {
        let byName = Dictionary(tracks.map { ($0.url.lastPathComponent.lowercased(), $0) },
                                uniquingKeysWith: { a, _ in a })
        let byTitle = Dictionary(tracks.map {
            (($0.artist + " - " + $0.title).lowercased(), $0)
        }, uniquingKeysWith: { a, _ in a })

        var songs: [String] = []
        var pending: String?
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            if line.hasPrefix("#EXTINF:") {
                if let comma = line.firstIndex(of: ",") {
                    pending = String(line[line.index(after: comma)...]).trimmingCharacters(in: .whitespaces)
                }
                continue
            }
            if line.hasPrefix("#") { continue }
            let file = (line as NSString).lastPathComponent
            var match: Track?
            if let t = byName[file.lowercased()] {
                match = t
            } else if let pending, let t = byTitle[pending.lowercased()] {
                match = t
            }
            if let t = match, !songs.contains(t.url.lastPathComponent) {
                songs.append(t.url.lastPathComponent)
            }
            pending = nil
        }

        var p = Playlist(name: name.isEmpty ? "Imported Playlist" : name)
        p.songs = songs
        return p
    }
}
