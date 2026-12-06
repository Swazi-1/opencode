import AVFoundation
import Foundation
import Observation
import SwiftUI

// MARK: - Look

/// Settings → Appearance. Applied to the whole app at launch.
enum ThemeMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// The tint color for controls and links.
enum AppAccent: String, CaseIterable, Identifiable {
    case pulse, blue, indigo, teal, green, orange, pink

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pulse: return "Pulse"
        case .blue: return "Blue"
        case .indigo: return "Indigo"
        case .teal: return "Teal"
        case .green: return "Green"
        case .orange: return "Orange"
        case .pink: return "Pink"
        }
    }

    var color: Color {
        switch self {
        case .pulse: return .pulse
        case .blue: return .blue
        case .indigo: return .indigo
        case .teal: return .teal
        case .green: return .green
        case .orange: return .orange
        case .pink: return .pink
        }
    }

    static func named(_ raw: String) -> AppAccent {
        AppAccent(rawValue: raw) ?? .pulse
    }
}

// MARK: - Tags

/// What Pulse reads from a song's tags once, then keeps in a small file.
struct TrackMeta: Codable, Hashable, Sendable {
    var album = ""
    var artist = ""
    var genre = ""
    var year = 0
    var track = 0
    var duration: Double = 0
}

struct AlbumGroup: Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let year: Int
    let tracks: [Track]
    let duration: Double
}

struct ArtistGroup: Identifiable, Hashable {
    let id: String
    let name: String
    let tracks: [Track]
    let duration: Double
}

struct GenreGroup: Identifiable, Hashable {
    let id: String
    let name: String
    let tracks: [Track]
    let duration: Double
}

/// Reads album, genre, year, track number and length from the files in the background and caches them,
/// so Albums, Artists and Genres open instantly and launch never re-reads every file.
@MainActor @Observable
final class TagIndex {
    static let shared = TagIndex()

    private(set) var meta: [String: TrackMeta] = [:]
    private(set) var scanning = false
    private(set) var scanned = 0
    private(set) var total = 0

    var progress: Double {
        total > 0 ? min(1, Double(scanned) / Double(total)) : 0
    }

    @ObservationIgnored private let fileURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("metadata.json")
    @ObservationIgnored private var active: Task<Void, Never>?
    @ObservationIgnored private var generation = 0

    private init() {
        load()
    }

    // MARK: Reading

    func meta(for track: Track) -> TrackMeta {
        meta[track.url.lastPathComponent] ?? TrackMeta()
    }

    func duration(_ track: Track) -> Double {
        meta(for: track).duration
    }

    func albumName(_ track: Track) -> String {
        let a = meta(for: track).album
        return a.isEmpty ? "Unknown Album" : a
    }

    func artistName(_ track: Track) -> String {
        if !track.artist.isEmpty { return track.artist }
        let a = meta(for: track).artist
        return a.isEmpty ? "Unknown Artist" : a
    }

    func genreName(_ track: Track) -> String {
        let g = meta(for: track).genre
        return g.isEmpty ? "Unknown Genre" : g
    }

    /// Fills in tags for songs that haven't been read yet. Safe to call on every screen.
    func scan(_ tracks: [Track]) {
        let alive = Set(tracks.map { $0.url.lastPathComponent })
        if meta.contains(where: { !alive.contains($0.key) }) {
            meta = meta.filter { alive.contains($0.key) }
            save()
        }
        total = tracks.count
        let missing = tracks.filter { meta[$0.url.lastPathComponent] == nil }
        if !scanning { scanned = total - missing.count }
        guard !missing.isEmpty, !scanning else { return }
        scanning = true
        generation &+= 1
        let gen = generation
        let base = total - missing.count
        active?.cancel()
        active = Task { [weak self] in
            guard let self else { return }
            for (i, t) in missing.enumerated() {
                if Task.isCancelled { break }
                let m = await TagIndex.read(t.url)
                guard self.generation == gen else { return }
                self.meta[t.url.lastPathComponent] = m
                if (i + 1) % 4 == 0 || i == missing.count - 1 {
                    self.scanned = base + i + 1
                }
                if (i + 1) % 8 == 0 { self.save() }
            }
            guard self.generation == gen else { return }
            self.scanning = false
            self.scanned = self.total
            self.save()
        }
    }

    /// Drops everything read so far and reads it again (Tools → Rebuild Tag Index).
    func rebuild(_ tracks: [Track]) {
        generation &+= 1
        active?.cancel()
        active = nil
        scanning = false
        meta = [:]
        save()
        total = tracks.count
        scanned = 0
        scan(tracks)
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let saved = try? JSONDecoder().decode([String: TrackMeta].self, from: data) else { return }
        meta = saved
    }

    private func save() {
        try? JSONEncoder().encode(meta).write(to: fileURL, options: .atomic)
    }

    nonisolated static func read(_ url: URL) async -> TrackMeta {
        var m = TrackMeta()
        let asset = AVURLAsset(url: url)
        if let d = try? await asset.load(.duration), d.seconds.isFinite, d.seconds > 0 {
            m.duration = d.seconds
        }
        if let common = try? await asset.load(.commonMetadata) {
            for item in common {
                guard let value = (try? await item.load(.stringValue))?
                    .trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { continue }
                if item.commonKey == .commonKeyAlbumName {
                    if m.album.isEmpty { m.album = value }
                } else if item.commonKey == .commonKeyArtist {
                    if m.artist.isEmpty { m.artist = value }
                } else if item.commonKey == .commonKeyCreationDate {
                    if m.year == 0 { m.year = year(in: value) }
                }
            }
        }
        if let all = try? await asset.load(.metadata) {
            for item in all {
                let id = (item.identifier?.rawValue ?? "").lowercased()
                guard let value = (try? await item.load(.stringValue))?
                    .trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { continue }
                if m.genre.isEmpty,
                   id.contains("genre") || id.contains("gnre") || id.contains("gen") || id.contains("tcon") {
                    m.genre = value
                }
                if m.track == 0, id.contains("trck") || id.contains("trkn") || id.contains("track") {
                    m.track = leadingInt(value)
                }
                if m.year == 0, id.contains("year") || id.contains("tyer") || id.contains("tdrc")
                    || id.contains("day") || id.contains("date") {
                    m.year = year(in: value)
                }
                if m.album.isEmpty, id.contains("alb") && !id.contains("artist") {
                    m.album = value
                }
                if m.artist.isEmpty, id.contains("artist") || id.contains("performer") || id.contains("tpe1") {
                    m.artist = value
                }
            }
        }
        return m
    }

    nonisolated private static func year(in text: String) -> Int {
        for run in text.split(whereSeparator: { !$0.isNumber }) where run.count == 4 {
            if let y = Int(String(run)), y >= 1800, y <= 2200 { return y }
        }
        return 0
    }

    nonisolated private static func leadingInt(_ text: String) -> Int {
        let digits = text.prefix { $0.isNumber }
        return Int(String(digits)) ?? 0
    }

    // MARK: Grouping

    func albums(_ tracks: [Track]) -> [AlbumGroup] {
        var drafts: [String: AlbumGroupDraft] = [:]
        for t in tracks {
            let m = meta(for: t)
            let title = m.album.isEmpty ? "Unknown Album" : m.album
            let artist = artistName(t)
            let key = title.lowercased() + "\u{1}" + artist.lowercased()
            var d = drafts[key] ?? AlbumGroupDraft(title: title, artist: artist, year: m.year)
            d.tracks.append(t)
            d.duration += m.duration
            if d.year == 0 { d.year = m.year }
            drafts[key] = d
        }
        return drafts.map { key, d in
            AlbumGroup(id: key, title: d.title, artist: d.artist, year: d.year,
                       tracks: d.tracks.sorted(by: trackOrder), duration: d.duration)
        }
        .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    func artists(_ tracks: [Track]) -> [ArtistGroup] {
        var drafts: [String: ArtistGroupDraft] = [:]
        for t in tracks {
            let name = artistName(t)
            let key = name.lowercased()
            var d = drafts[key] ?? ArtistGroupDraft(name: name)
            d.tracks.append(t)
            d.duration += meta(for: t).duration
            drafts[key] = d
        }
        return drafts.map { key, d in
            ArtistGroup(id: key, name: d.name,
                        tracks: d.tracks.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending },
                        duration: d.duration)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func genres(_ tracks: [Track]) -> [GenreGroup] {
        var drafts: [String: GenreGroupDraft] = [:]
        for t in tracks {
            let name = genreName(t)
            let key = name.lowercased()
            var d = drafts[key] ?? GenreGroupDraft(name: name)
            d.tracks.append(t)
            d.duration += meta(for: t).duration
            drafts[key] = d
        }
        return drafts.map { key, d in
            GenreGroup(id: key, name: d.name,
                       tracks: d.tracks.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending },
                       duration: d.duration)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Track number first (when the tags have one), then title.
    private func trackOrder(_ a: Track, _ b: Track) -> Bool {
        let ta = meta(for: a).track
        let tb = meta(for: b).track
        if ta > 0, tb > 0, ta != tb { return ta < tb }
        return a.title.localizedStandardCompare(b.title) == .orderedAscending
    }
}

private struct AlbumGroupDraft {
    let title: String
    let artist: String
    var year: Int
    var tracks: [Track] = []
    var duration: Double = 0
}

private struct ArtistGroupDraft {
    let name: String
    var tracks: [Track] = []
    var duration: Double = 0
}

private struct GenreGroupDraft {
    let name: String
    var tracks: [Track] = []
    var duration: Double = 0
}

// MARK: - Playlists

struct Playlist: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var songs: [String] = []
    var created = Date.now
}

@MainActor @Observable
final class PlaylistStore {
    static let shared = PlaylistStore()

    private(set) var lists: [Playlist] = []

    @ObservationIgnored private let fileURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Playlists.json", isDirectory: false)

    private init() {
        load()
    }

    private func index(_ id: UUID) -> Int? {
        lists.firstIndex { $0.id == id }
    }

    func playlist(_ id: UUID) -> Playlist? {
        lists.first { $0.id == id }
    }

    @discardableResult
    func create(_ name: String) -> Playlist {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = Playlist(name: clean.isEmpty ? "New Playlist" : clean)
        lists.append(p)
        save()
        return p
    }

    func rename(_ id: UUID, to name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let i = index(id), !clean.isEmpty else { return }
        lists[i].name = clean
        save()
    }

    func delete(_ id: UUID) {
        lists.removeAll { $0.id == id }
        save()
    }

    func duplicate(_ id: UUID) {
        guard let p = playlist(id) else { return }
        var copy = p
        copy.id = UUID()
        copy.name = p.name + " Copy"
        copy.created = .now
        lists.append(copy)
        save()
    }

    func add(_ track: Track, to id: UUID) {
        guard let i = index(id) else { return }
        let key = track.url.lastPathComponent
        guard !lists[i].songs.contains(key) else { return }
        lists[i].songs.append(key)
        save()
    }

    func remove(_ track: Track, from id: UUID) {
        guard let i = index(id) else { return }
        lists[i].songs.removeAll { $0 == track.url.lastPathComponent }
        save()
    }

    func remove(at offsets: IndexSet, from id: UUID, visible: [Track]) {
        guard let i = index(id) else { return }
        let names = Set(offsets.compactMap { visible.indices.contains($0) ? visible[$0].url.lastPathComponent : nil })
        lists[i].songs.removeAll { names.contains($0) }
        save()
    }

    func move(_ id: UUID, from: IndexSet, to: Int) {
        guard let i = index(id) else { return }
        lists[i].songs.move(fromOffsets: from, toOffset: to)
        save()
    }

    func contains(_ track: Track, in id: UUID) -> Bool {
        playlist(id)?.songs.contains(track.url.lastPathComponent) ?? false
    }

    func tracks(_ id: UUID, all: [Track]) -> [Track] {
        guard let p = playlist(id) else { return [] }
        let byName = Dictionary(all.map { ($0.url.lastPathComponent, $0) }, uniquingKeysWith: { a, _ in a })
        return p.songs.compactMap { byName[$0] }
    }

    func duration(_ id: UUID, all: [Track]) -> Double {
        let index = TagIndex.shared
        return tracks(id, all: all).reduce(0) { $0 + index.duration($1) }
    }

    func exportData() -> Data? {
        try? JSONEncoder().encode(lists)
    }

    func importLists(_ incoming: [Playlist], merge: Bool) {
        if merge {
            for p in incoming {
                if let i = lists.firstIndex(where: { $0.id == p.id || $0.name == p.name }) {
                    for s in p.songs where !lists[i].songs.contains(s) {
                        lists[i].songs.append(s)
                    }
                } else {
                    lists.append(p)
                }
            }
        } else {
            lists = incoming
        }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let saved = try? JSONDecoder().decode([Playlist].self, from: data) else { return }
        lists = saved
    }

    private func save() {
        try? JSONEncoder().encode(lists).write(to: fileURL, options: .atomic)
    }
}

/// The four playlists Pulse keeps in sync with the library, without storing any songs.
enum SmartList: String, CaseIterable, Identifiable {
    case favorites, recentlyAdded, mostPlayed, neverPlayed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .favorites: return "Favorites"
        case .recentlyAdded: return "Recently Added"
        case .mostPlayed: return "Most Played"
        case .neverPlayed: return "Never Played"
        }
    }

    var icon: String {
        switch self {
        case .favorites: return "star.fill"
        case .recentlyAdded: return "clock.badge.checkmark"
        case .mostPlayed: return "flame.fill"
        case .neverPlayed: return "moon.zzz.fill"
        }
    }

    var colors: [Color] {
        switch self {
        case .favorites: return [.yellow, .orange]
        case .recentlyAdded: return [.teal, .blue]
        case .mostPlayed: return [.orange, .pink]
        case .neverPlayed: return [.indigo, .purple]
        }
    }

    @MainActor
    func tracks(_ player: Player) -> [Track] {
        let s = player.stats
        switch self {
        case .favorites:
            return player.tracks.filter { player.isFavorite($0) }
        case .recentlyAdded:
            return player.tracks.sorted { $0.added > $1.added }
        case .mostPlayed:
            let played = player.tracks.filter {
                (s.songPlays[$0.url.lastPathComponent] ?? 0) > 0 || (s.songs[$0.url.lastPathComponent] ?? 0) >= 1
            }
            return played.sorted {
                (s.songPlays[$0.url.lastPathComponent] ?? 0, s.songs[$0.url.lastPathComponent] ?? 0)
                    > (s.songPlays[$1.url.lastPathComponent] ?? 0, s.songs[$1.url.lastPathComponent] ?? 0)
            }
        case .neverPlayed:
            return player.tracks.filter { s.songs[$0.url.lastPathComponent] == nil }
        }
    }
}

// MARK: - Bookmarks

struct Bookmark: Identifiable, Codable, Hashable {
    var id = UUID()
    var song: String
    var title: String
    var artist: String
    var time: Double
    var created = Date.now
}

@MainActor @Observable
final class BookmarkStore {
    static let shared = BookmarkStore()

    private(set) var items: [Bookmark] = []

    @ObservationIgnored private let fileURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Bookmarks.json", isDirectory: false)

    private init() {
        load()
    }

    func add(_ track: Track, at time: Double) {
        let b = Bookmark(song: track.url.lastPathComponent, title: track.title, artist: track.artist,
                         time: max(0, time))
        items.insert(b, at: 0)
        save()
    }

    func remove(_ b: Bookmark) {
        items.removeAll { $0.id == b.id }
        save()
    }

    func forSong(_ track: Track) -> [Bookmark] {
        items.filter { $0.song == track.url.lastPathComponent }.sorted { $0.time < $1.time }
    }

    func track(for b: Bookmark, in tracks: [Track]) -> Track? {
        tracks.first { $0.url.lastPathComponent == b.song }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let saved = try? JSONDecoder().decode([Bookmark].self, from: data) else { return }
        items = saved
    }

    private func save() {
        try? JSONEncoder().encode(items).write(to: fileURL, options: .atomic)
    }
}

// MARK: - A-B loop

/// Repeats the stretch between A and B by nudging playback back to A when it reaches B.
@MainActor @Observable
final class LoopAB {
    static let shared = LoopAB()

    private(set) var a: TimeInterval?
    private(set) var b: TimeInterval?
    private(set) var active = false

    @ObservationIgnored private weak var player: Player?
    @ObservationIgnored private var track: String?
    @ObservationIgnored private var task: Task<Void, Never>?

    private init() {}

    func setA(_ p: Player) {
        player = p
        track = p.current?.url.lastPathComponent
        a = p.time
        b = nil
        stopLoop()
        Haptic.success()
    }

    func setB(_ p: Player) {
        guard let a else { return }
        player = p
        let t = p.time
        guard t > a + 0.5 else { return }
        b = t
        start()
        Haptic.success()
    }

    func start() {
        guard a != nil, b != nil else { return }
        active = true
        task?.cancel()
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, self.active else { return }
                try? await Task.sleep(for: .milliseconds(120))
                guard let p = self.player else { self.stop(); return }
                if self.track != p.current?.url.lastPathComponent {
                    self.stop()
                    return
                }
                guard let a = self.a, let b = self.b, p.isPlaying, p.time >= b else { continue }
                p.seek(a)
            }
        }
    }

    func stop() {
        stopLoop()
        a = nil
        b = nil
        player = nil
        track = nil
    }

    private func stopLoop() {
        active = false
        task?.cancel()
        task = nil
    }
}

// MARK: - Similar songs

@MainActor
enum Similar {
    /// Appends songs by the same artist or genre (or anything, if there are none) to the queue.
    @discardableResult
    static func add(to player: Player, limit: Int = 20) -> Int {
        guard let current = player.current else { return 0 }
        let index = TagIndex.shared
        let genre = index.meta(for: current).genre
        let artist = current.artist
        let queued = Set(player.upNext.map { $0.url })
        var added = 0

        for t in player.tracks where t != current && !queued.contains(t.url) && added < limit {
            let sameGenre = !genre.isEmpty && index.meta(for: t).genre.caseInsensitiveCompare(genre) == .orderedSame
            let sameArtist = !artist.isEmpty && t.artist.caseInsensitiveCompare(artist) == .orderedSame
            if sameGenre || sameArtist {
                player.addToQueue(t)
                added += 1
            }
        }
        if added == 0 {
            for t in player.tracks.shuffled() where t != current && !queued.contains(t.url) && added < limit {
                player.addToQueue(t)
                added += 1
            }
        }
        return added
    }
}

// MARK: - Formatting

enum Fmt {
    /// "3 hr, 12 min"
    static func total(_ seconds: Double) -> String {
        guard seconds >= 1 else { return "0 min" }
        return Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes],
                                                          width: .abbreviated, maximumUnitCount: 2))
    }

    /// "3:42"
    static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    static func songs(_ n: Int) -> String { n == 1 ? "1 song" : "\(n) songs" }
}

// MARK: - Reset

enum AppReset {
    /// Only settings: songs, favorites, playlists, bookmarks and listening stats stay.
    static func settings() {
        let keys = ["sort", "albumSort", "favoritesOnly", "shuffle", "repeat", "alwaysShuffle", "crossfade",
                    "haptics", "coverColor", "eqEnabled", "eqPreset", "eqGains", "appearance",
                    "accent", "spotlight", "keepAwake", "weeklyGoalMinutes", "playerTheme"]
        let d = UserDefaults.standard
        for k in keys { d.removeObject(forKey: k) }
    }
}
