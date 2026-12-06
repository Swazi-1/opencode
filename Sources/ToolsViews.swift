import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

// MARK: - Tools

struct ToolsView: View {
    var body: some View {
        List {
            Section("Library") {
                NavigationLink { DuplicatesView() } label: {
                    ExtraNavRow(icon: "doc.on.doc.fill", colors: [.orange, .red], title: "Duplicate Songs",
                                subtitle: "Same title and artist, twice")
                }
                NavigationLink { MissingArtworkView() } label: {
                    ExtraNavRow(icon: "photo.badge.exclamationmark", colors: [.purple, .pink], title: "Missing Artwork",
                                subtitle: "Find songs without a cover")
                }
                NavigationLink { BookmarksView() } label: {
                    ExtraNavRow(icon: "bookmark.fill", colors: [.blue, .indigo], title: "Bookmarks",
                                subtitle: "Saved moments inside songs")
                }
            }
            Section("Insights") {
                NavigationLink { HeatmapView() } label: {
                    ExtraNavRow(icon: "square.grid.3x3.fill", colors: [.green, .teal], title: "Listening Heatmap",
                                subtitle: "A year of listening at a glance")
                }
                NavigationLink { WrappedView() } label: {
                    ExtraNavRow(icon: "sparkles", colors: [.pink, .purple], title: "Year in Review",
                                subtitle: "Share your year in music")
                }
                NavigationLink { TopSongsView() } label: {
                    ExtraNavRow(icon: "music.note", colors: [.pink, .red], title: "Top Songs",
                                subtitle: "Every song, ranked")
                }
            }
            Section("Data") {
                NavigationLink { DataToolsView() } label: {
                    ExtraNavRow(icon: "externaldrive.fill", colors: [.gray, .blue], title: "Backup & Export",
                                subtitle: "CSV, playlists, Spotlight, reset")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Tools")
    }
}

// MARK: - Duplicates

struct DuplicateGroup: Identifiable {
    let id: String
    let title: String
    let artist: String
    let tracks: [Track]
}

struct DuplicatesView: View {
    @Environment(Player.self) private var player
    @State private var trim: DuplicateGroup?

    private var groups: [DuplicateGroup] {
        var map: [String: [Track]] = [:]
        for t in player.tracks {
            let title = t.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let artist = t.artist.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            map[title + "\u{1}" + artist, default: []].append(t)
        }
        return map.compactMap { key, tracks in
            guard tracks.count > 1 else { return nil }
            let first = tracks[0]
            return DuplicateGroup(id: key, title: first.title, artist: first.artist, tracks: tracks)
        }
        .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    var body: some View {
        Group {
            if groups.isEmpty {
                ContentUnavailableView("No Duplicates", systemImage: "doc.on.doc",
                                       description: Text("No two songs share a title and artist."))
            } else {
                List {
                    ForEach(groups) { g in
                        Section {
                            ForEach(g.tracks) { t in
                                HStack(spacing: 12) {
                                    ArtworkView(url: t.url, size: 44, radius: 6)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(t.title).lineLimit(1)
                                        Text("\(t.url.pathExtension.uppercased()) · \(t.added.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                    Button(role: .destructive) {
                                        player.pendingDelete = t
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.borderless)
                                }
                                .padding(.vertical, 2)
                            }
                        } header: {
                            HStack {
                                Text("\(g.title) — \(g.artist.isEmpty ? "Unknown Artist" : g.artist)")
                                    .lineLimit(1)
                                Spacer()
                                Button("Keep First") { trim = g }
                                    .font(.caption.weight(.semibold))
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Duplicates")
        .confirmationDialog("Delete Extra Copies?",
                            isPresented: Binding(get: { trim != nil }, set: { if !$0 { trim = nil } }),
                            titleVisibility: .visible,
                            presenting: trim) { g in
            Button("Delete \(g.tracks.count - 1) Copies", role: .destructive) {
                for t in g.tracks.dropFirst() { player.delete(t) }
                Haptic.warning()
            }
        } message: { g in
            Text("“\(g.title)” keeps the first copy. The other \(g.tracks.count - 1) files are removed for good.")
        }
    }
}

// MARK: - Missing artwork

struct MissingArtworkView: View {
    @Environment(Player.self) private var player
    @State private var missing: [Track] = []
    @State private var scanning = false
    @State private var checked = 0
    @State private var totalCount = 0

    var body: some View {
        List {
            if scanning {
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Checking covers…")
                            Text("\(checked) of \(totalCount)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            if missing.isEmpty && !scanning {
                Section {
                    if player.tracks.isEmpty {
                        ContentUnavailableView("No Songs Yet", systemImage: "music.note",
                                               description: Text("Add songs and their covers show up here."))
                            .listRowBackground(Color.clear)
                    } else {
                        ContentUnavailableView("Every Song Has a Cover", systemImage: "checkmark.seal.fill",
                                               description: Text("Nice. Nothing to fix."))
                            .listRowBackground(Color.clear)
                    }
                }
            }
            ForEach(missing) { t in
                NavigationLink { CoverPickerView(track: t) } label: {
                    HStack(spacing: 12) {
                        ArtworkView(url: t.url, size: 44, radius: 6)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(t.title).foregroundStyle(.primary).lineLimit(1)
                            Text(t.artist.isEmpty ? "Unknown Artist" : t.artist)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Text("Set Cover").font(.caption.weight(.semibold)).foregroundStyle(Color.pulse)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Missing Artwork")
        .toolbar {
            ToolbarItem {
                Button("Scan Again", systemImage: "arrow.clockwise") {
                    Task { await scan() }
                }
                .disabled(scanning)
            }
        }
        .task { await scan() }
    }

    private func scan() async {
        guard !scanning else { return }
        scanning = true
        checked = 0
        totalCount = player.tracks.count
        var found: [Track] = []
        for (i, t) in player.tracks.enumerated() {
            if Task.isCancelled { break }
            if await Artwork.load(t.url, px: 96) == nil { found.append(t) }
            checked = i + 1
            if i % 4 == 0 { missing = found }
        }
        missing = found
        scanning = false
    }
}

// MARK: - Cover picker

struct CoverPickerView: View {
    @Environment(Player.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var item: PhotosPickerItem?
    @State private var version = 0
    @State private var working = false
    @State private var failed = false

    let track: Track
    let targets: [Track]

    init(track: Track, targets: [Track]? = nil) {
        self.track = track
        self.targets = targets ?? [track]
    }

    private var hasCustom: Bool { Artwork.hasCustomCover(track.url) }

    var body: some View {
        List {
            Section {
                VStack(spacing: 14) {
                    ArtworkView(url: track.url, size: 190, radius: 14)
                        .id(version)
                        .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
                    PhotosPicker(selection: $item, matching: .images) {
                        Label(targets.count > 1 ? "Choose Cover for \(targets.count) Songs" : "Choose Cover",
                              systemImage: "photo")
                            .font(.body.weight(.medium))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.pulse)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }

            if hasCustom {
                Section {
                    Button(role: .destructive) {
                        Artwork.setCustomCover(nil, for: targets.map(\.url))
                        player.refreshArtwork()
                        version += 1
                        Haptic.warning()
                    } label: {
                        Label("Remove Custom Cover", systemImage: "trash")
                    }
                }
            }

            Section {
                Text("The image is saved inside Pulse for \(targets.count > 1 ? "these songs" : "this song") and used on the song list, the player and the lock screen. Your audio file is never changed.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Cover Art")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if working {
                ProgressView("Saving cover…")
                    .padding(20)
                    .background(.regularMaterial, in: .rect(cornerRadius: 16, style: .continuous))
            }
        }
        .alert("Couldn't Use That Image", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        }
        .onChange(of: item) { _, new in
            guard let new else { return }
            working = true
            Task {
                guard let data = try? await new.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else {
                    failed = true
                    working = false
                    return
                }
                Artwork.setCustomCover(image, for: targets.map(\.url))
                player.refreshArtwork()
                version += 1
                working = false
                Haptic.success()
            }
        }
    }
}

// MARK: - Bookmarks

struct BookmarksView: View {
    @Environment(Player.self) private var player
    @State private var store = BookmarkStore.shared

    var body: some View {
        Group {
            if store.items.isEmpty {
                ContentUnavailableView("No Bookmarks", systemImage: "bookmark",
                                       description: Text("Save a moment with the bookmark button while a song plays."))
            } else {
                List {
                    ForEach(store.items) { b in
                        Button {
                            play(b)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "bookmark.fill")
                                    .font(.footnote)
                                    .foregroundStyle(Color.pulse)
                                    .frame(width: 26)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(b.title).foregroundStyle(.primary).lineLimit(1)
                                    Text(b.artist.isEmpty ? "Unknown Artist" : b.artist)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 6)
                                Text(Fmt.clock(b.time))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 3)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.remove(b)
                                Haptic.warning()
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Bookmarks")
        .toolbar {
            ToolbarItem {
                Button("Bookmark Now", systemImage: "bookmark.badge.plus") {
                    if let t = player.current {
                        store.add(t, at: player.time)
                        Haptic.success()
                    }
                }
                .disabled(player.current == nil)
            }
        }
    }

    private func play(_ b: Bookmark) {
        guard let t = store.track(for: b, in: player.tracks) else { return }
        Haptic.tap()
        player.play(t)
        let target = b.time
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            player.seek(target)
        }
    }
}

// MARK: - Player tools

struct PlayerToolsView: View {
    @Environment(Player.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var store = BookmarkStore.shared
    @State private var loop = LoopAB.shared
    @State private var index = TagIndex.shared
    @AppStorage("keepAwake") private var keepAwake = false
    @State private var customMinutes = 30
    @State private var confirmShuffle = false
    @State private var added = 0

    private var remaining: Double {
        let after = player.upNext.reduce(0) { $0 + index.duration($1) }
        return max(0, player.duration - player.time) + after
    }

    var body: some View {
        NavigationStack {
            List {
                if let t = player.current {
                    Section {
                        HStack(spacing: 14) {
                            ArtworkView(url: t.url, size: 56, radius: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.title).font(.headline).lineLimit(1)
                                Text(t.artist).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                                Text("\(Fmt.clock(player.time)) / \(Fmt.clock(player.duration))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            Spacer(minLength: 0)
                            Button(player.isPlaying ? "Pause" : "Play",
                                   systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                                Haptic.tap()
                                player.toggle()
                            }
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .buttonStyle(.bordered)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Jump") {
                    HStack(spacing: 10) {
                        jump(-30)
                        jump(-10)
                        jump(10)
                        jump(30)
                    }
                    .frame(maxWidth: .infinity)
                }

                Section("A–B Loop") {
                    HStack(spacing: 10) {
                        Button("Set Start", systemImage: "a.circle.fill") {
                            loop.setA(player)
                        }
                        Button("Set End", systemImage: "b.circle.fill") {
                            loop.setB(player)
                        }
                        .disabled(loop.a == nil)
                    }
                    if let a = loop.a {
                        LabeledContent("Start", value: Fmt.clock(a))
                        if let b = loop.b { LabeledContent("End", value: Fmt.clock(b)) }
                    }
                    if loop.active {
                        Button("Stop Loop", systemImage: "stop.fill") { loop.stop() }
                    } else if loop.a != nil && loop.b != nil {
                        Button("Start Loop", systemImage: "repeat") { loop.start() }
                    }
                    if loop.a != nil || loop.b != nil {
                        Button("Clear A–B", systemImage: "xmark.circle") { loop.stop() }
                    }
                }

                Section("Bookmarks") {
                    Button {
                        if let t = player.current {
                            store.add(t, at: player.time)
                            Haptic.success()
                        }
                    } label: {
                        Label("Bookmark at \(Fmt.clock(player.time))", systemImage: "bookmark.badge.plus")
                    }
                    .disabled(player.current == nil)
                    NavigationLink { BookmarksView() } label: {
                        Label("All Bookmarks", systemImage: "bookmark")
                    }
                }

                Section("Sleep Timer") {
                    if let status = player.sleepStatus {
                        Label(status, systemImage: "moon.zzz.fill")
                            .foregroundStyle(.secondary)
                        Button(role: .destructive) {
                            player.setSleepTimer(minutes: nil)
                            Haptic.tap()
                        } label: {
                            Label("Turn Off Timer", systemImage: "xmark.circle")
                        }
                    }
                    HStack(spacing: 10) {
                        ForEach([15, 30, 45, 60], id: \.self) { m in
                            Button(m == 60 ? "1h" : "\(m)m") {
                                player.setSleepTimer(minutes: m)
                                Haptic.success()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    Stepper("Custom: \(customMinutes) min", value: $customMinutes, in: 5...180, step: 5)
                    Button("Start \(customMinutes) Minute Timer", systemImage: "play.fill") {
                        player.setSleepTimer(minutes: customMinutes)
                        Haptic.success()
                    }
                    Button("Stop After This Song", systemImage: "music.note") {
                        player.sleepAtEndOfSong()
                        Haptic.success()
                    }
                }

                Section("Queue") {
                    LabeledContent("Up Next", value: "\(player.upNext.count) songs")
                    LabeledContent("Time Left", value: Fmt.total(remaining))
                    Button("Shuffle Up Next", systemImage: "shuffle") { confirmShuffle = true }
                        .disabled(player.upNext.count < 2)
                    Button("Add Similar Songs", systemImage: "sparkles") {
                        added = Similar.add(to: player)
                        Haptic.success()
                    }
                    .disabled(player.current == nil)
                    if added > 0 {
                        Text("Added \(added) songs to Up Next")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Button(role: .destructive) {
                        player.clearQueue()
                        Haptic.warning()
                    } label: {
                        Label("Clear Queue", systemImage: "trash")
                    }
                    .disabled(player.upNext.isEmpty)
                }

                Section("Player") {
                    Toggle(isOn: $keepAwake) {
                        Label("Keep Screen Awake", systemImage: "sun.max.fill")
                    }
                    .tint(.pulse)
                    ShareLink(item: shareText) {
                        Label("Share Now Playing", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Player Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
            .confirmationDialog("Shuffle Up Next?",
                                isPresented: $confirmShuffle,
                                titleVisibility: .visible) {
                Button("Shuffle \(player.upNext.count) Songs") {
                    let list = player.upNext.shuffled()
                    player.clearQueue()
                    for t in list { player.addToQueue(t) }
                    Haptic.success()
                }
            } message: {
                Text("The songs waiting in the queue play in a new random order.")
            }
            .task { index.scan(player.tracks) }
        }
    }

    private func jump(_ seconds: Double) -> some View {
        Button {
            Haptic.tap()
            player.seek(player.time + seconds)
        } label: {
            VStack(spacing: 2) {
                Image(systemName: seconds == -10 ? "gobackward.10"
                                  : seconds == 10 ? "goforward.10"
                                  : seconds < 0 ? "gobackward" : "goforward")
                    .font(.headline)
                Text("\(Int(abs(seconds)))s").font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.bordered)
    }

    private var shareText: String {
        guard let t = player.current else { return "Listening with Pulse" }
        let album = TagIndex.shared.meta(for: t).album
        var text = "\(t.title) — \(t.artist.isEmpty ? "Unknown Artist" : t.artist)"
        if !album.isEmpty { text += " (\(album))" }
        return text
    }
}

// MARK: - Data tools

struct DataToolsView: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared
    @State private var store = PlaylistStore.shared
    @AppStorage("spotlight") private var spotlight = false

    @State private var csvURL: URL?
    @State private var listsURL: URL?
    @State private var importingLists = false
    @State private var pendingLists: [Playlist]?
    @State private var importFailed = false
    @State private var confirmReset = false

    var body: some View {
        List {
            Section {
                if let csvURL {
                    ShareLink(item: csvURL) {
                        Label("Share Songs CSV", systemImage: "tablecells")
                    }
                } else {
                    Button {
                        csvURL = Exports.writeCSV(tracks: player.tracks, index: index, stats: player.stats)
                        Haptic.success()
                    } label: {
                        Label("Prepare Songs CSV", systemImage: "tablecells")
                    }
                }
                if let listsURL {
                    ShareLink(item: listsURL) {
                        Label("Share Playlist Backup", systemImage: "music.note.list")
                    }
                } else {
                    Button {
                        listsURL = Exports.writePlaylists(store.lists)
                        Haptic.success()
                    } label: {
                        Label("Prepare Playlist Backup", systemImage: "music.note.list")
                    }
                }
            } header: {
                Text("Export")
            } footer: {
                Text("CSV opens in Numbers or Excel. The playlist backup can be restored on a new phone.")
            }

            Section("Restore") {
                Button("Import Playlist Backup", systemImage: "square.and.arrow.down") {
                    importingLists = true
                }
            }

            Section {
                Toggle(isOn: $spotlight) {
                    HStack(spacing: 14) {
                        IconTile(systemImage: "magnifyingglass", colors: [.blue, .teal])
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Spotlight Search")
                            Text("Find and play songs from iOS Search")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .tint(.pulse)
                Button("Update Search Index", systemImage: "arrow.clockwise") {
                    index.scan(player.tracks)
                    Spotlight.update(player.tracks, index: index)
                    Haptic.success()
                }
            } header: {
                Text("Spotlight")
            } footer: {
                Text("Songs you tap in Search open in Pulse and start playing.")
            }

            Section("Library Index") {
                Button("Rebuild Tag Index", systemImage: "arrow.triangle.2.circlepath") {
                    index.rebuild(player.tracks)
                    Haptic.success()
                }
                LabeledContent("Songs Indexed", value: "\(index.meta.count)")
                if index.scanning {
                    ProgressView(value: index.progress)
                }
            }

            Section {
                Button(role: .destructive) {
                    confirmReset = true
                } label: {
                    Label("Reset All Settings", systemImage: "arrow.counterclockwise")
                }
            } footer: {
                Text("Resets settings only. Songs, playlists, bookmarks and listening stats stay.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Backup & Export")
        .fileImporter(isPresented: $importingLists, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url),
                  let lists = try? JSONDecoder().decode([Playlist].self, from: data) else {
                importFailed = true
                return
            }
            pendingLists = lists
        }
        .confirmationDialog("Import Playlists?",
                            isPresented: Binding(get: { pendingLists != nil }, set: { if !$0 { pendingLists = nil } }),
                            titleVisibility: .visible,
                            presenting: pendingLists) { lists in
            Button("Add to My Playlists") {
                store.importLists(lists, merge: true)
                Haptic.success()
            }
            Button("Replace My Playlists", role: .destructive) {
                store.importLists(lists, merge: false)
                Haptic.success()
            }
        } message: { lists in
            Text("\(lists.count) playlists in this file.")
        }
        .alert("Can't Import", isPresented: $importFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("That file isn't a Pulse playlist backup.")
        }
        .confirmationDialog("Reset All Settings?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset Settings", role: .destructive) {
                AppReset.settings()
                Spotlight.clear()
                Haptic.warning()
            }
        } message: {
            Text("Appearance, playback and search settings go back to their defaults.")
        }
        .onChange(of: spotlight) { _, on in
            if on {
                index.scan(player.tracks)
                Spotlight.update(player.tracks, index: index)
                Haptic.success()
            } else {
                Spotlight.clear()
                Haptic.tap()
            }
        }
        .task { index.scan(player.tracks) }
    }
}
