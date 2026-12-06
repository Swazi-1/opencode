import SwiftUI

// MARK: - Browse

/// The sheet behind the Library's grid button: Song of the Day, quick links, albums, artists and genres.
struct BrowseView: View {
    @Environment(Player.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            BrowseContent()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", systemImage: "checkmark") { dismiss() }
                    }
                }
        }
        .songStatsSheet(player)
        .modifier(DeleteConfirm(active: true))
    }
}

extension View {
    /// Song Stats opened from a list that lives inside a sheet needs its own presenter.
    func songStatsSheet(_ player: Player) -> some View {
        sheet(item: Binding(get: { player.infoTrack }, set: { player.infoTrack = $0 })) {
            SongStatsView(track: $0)
        }
    }
}

/// Also used pushed from Settings, so it has no stack of its own.
struct BrowseContent: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared
    @State private var store = PlaylistStore.shared
    @State private var bookmarks = BookmarkStore.shared
    @State private var query = ""

    private var daily: Track? {
        guard !player.tracks.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 1
        return player.tracks[(day * 37 + 11) % player.tracks.count]
    }

    private var recent: [Track] {
        let byName = Dictionary(player.tracks.map { ($0.url.lastPathComponent, $0) }, uniquingKeysWith: { a, _ in a })
        return player.stats.lastPlayed.sorted { $0.value > $1.value }.compactMap { byName[$0.key] }
    }

    var body: some View {
        Group {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                scroll
            } else {
                BrowseSearch(query: query)
            }
        }
        .navigationTitle("Browse")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .automatic),
                    prompt: "Songs, albums, artists")
        .task { index.scan(player.tracks) }
    }

    private var albums: [AlbumGroup] { index.albums(player.tracks) }
    private var artists: [ArtistGroup] { index.artists(player.tracks) }
    private var genres: [GenreGroup] { index.genres(player.tracks) }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                if let daily {
                    DailyPickCard(track: daily)
                }
                quickActions
                quickGrid
                if !recent.isEmpty { recentSection }
                if !store.lists.isEmpty { playlistSection }
                if !albums.isEmpty { albumSection }
                if !artists.isEmpty { artistSection }
                if !genres.isEmpty { genreSection }
                librarySummary
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 34)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var quickGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                  spacing: 12) {
            Group {
                NavigationLink { AlbumsView() } label: {
                    QuickTile(icon: "square.stack", colors: [.blue, .indigo], title: "Albums",
                              detail: albums.count == 1 ? "1 album" : "\(albums.count) albums")
                }
                NavigationLink { ArtistsView() } label: {
                    QuickTile(icon: "music.mic", colors: [.teal, .green], title: "Artists",
                              detail: artists.count == 1 ? "1 artist" : "\(artists.count) artists")
                }
                NavigationLink { GenresView() } label: {
                    QuickTile(icon: "guitars.fill", colors: [.orange, .pink], title: "Genres",
                              detail: genres.count == 1 ? "1 genre" : "\(genres.count) genres")
                }
                NavigationLink { PlaylistsView() } label: {
                    QuickTile(icon: "music.note.list", colors: [.purple, .indigo], title: "Playlists",
                              detail: store.lists.isEmpty ? "Make your first" : "\(store.lists.count) playlists")
                }
                NavigationLink { FavoritesView() } label: {
                    QuickTile(icon: "star.fill", colors: [.yellow, .orange], title: "Favorites",
                              detail: player.favorites.count == 1 ? "1 song" : "\(player.favorites.count) songs")
                }
                NavigationLink { HistoryView() } label: {
                    QuickTile(icon: "clock.arrow.circlepath", colors: [.pink, .red], title: "History",
                              detail: recent.isEmpty ? "Nothing played yet" : "Last played")
                }
            }
            Group {
                NavigationLink { InsightsView() } label: {
                    QuickTile(icon: "chart.bar.xaxis", colors: [.green, .teal], title: "Insights",
                              detail: "Heatmap, wrapped, goals")
                }
                NavigationLink { ToolsView() } label: {
                    QuickTile(icon: "wrench.and.screwdriver.fill", colors: [.gray, .blue], title: "Tools",
                              detail: "Duplicates, covers, exports")
                }
                NavigationLink { RecentlyPlayedView() } label: {
                    QuickTile(icon: "clock.fill", colors: [.pink, .red], title: "Recently Played",
                              detail: recent.isEmpty ? "Nothing yet" : "\(recent.count) songs")
                }
                NavigationLink { RecentlyAddedView() } label: {
                    QuickTile(icon: "plus.circle.fill", colors: [.green, .mint], title: "Recently Added",
                              detail: "Newest first")
                }
                NavigationLink { MostPlayedView() } label: {
                    QuickTile(icon: "flame.fill", colors: [.orange, .red], title: "Most Played",
                              detail: "Your repeat list")
                }
                NavigationLink { BookmarksView() } label: {
                    QuickTile(icon: "bookmark.fill", colors: [.blue, .indigo], title: "Bookmarks",
                              detail: bookmarks.items.isEmpty ? "No moments saved" : "\(bookmarks.items.count) saved")
                }
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("Recently Played")
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(recent.prefix(10)) { t in
                        RecentCard(track: t, list: Array(recent.prefix(20)))
                    }
                }
                .padding(.horizontal, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var playlistSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("Playlists")
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(store.lists) { p in
                        NavigationLink { PlaylistDetailView(id: p.id) } label: {
                            PlaylistCard(playlist: p, tracks: store.tracks(p.id, all: player.tracks), size: 140)
                        }
                        .buttonStyle(CardPressStyle())
                    }
                }
                .padding(.horizontal, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var albumSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("Albums")
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(albums.prefix(10)) { a in
                        NavigationLink { AlbumDetailView(album: a) } label: {
                            AlbumCard(album: a, size: 140)
                        }
                        .buttonStyle(CardPressStyle())
                    }
                }
                .padding(.horizontal, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var artistSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("Artists")
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(artists.prefix(10)) { a in
                        NavigationLink { ArtistDetailView(artist: a) } label: {
                            VStack(spacing: 6) {
                                ArtworkView(url: a.tracks.first?.url, size: 76, radius: 38)
                                Text(a.name)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .frame(width: 84)
                            }
                        }
                        .buttonStyle(CardPressStyle())
                    }
                }
                .padding(.horizontal, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var genreSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("Genres")
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(genres.prefix(12)) { g in
                        NavigationLink { GenreDetailView(genre: g) } label: {
                            Text(g.name)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(Color(.secondarySystemGroupedBackground), in: .capsule)
                        }
                        .buttonStyle(CardPressStyle())
                    }
                }
                .padding(.horizontal, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func section(_ title: String) -> some View {
        Text(title)
            .font(.title3.bold())
            .padding(.leading, 4)
            .accessibilityAddTraits(.isHeader)
    }

    private var quickActions: some View {
        HStack(spacing: 12) {
            Button {
                Haptic.tap(.medium)
                player.playAll(player.tracks, shuffled: true)
            } label: {
                Label("Shuffle All", systemImage: "shuffle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(Color(.secondarySystemGroupedBackground), in: .capsule)
            }
            .buttonStyle(RowPressStyle())
            Button {
                if let t = player.tracks.randomElement() {
                    Haptic.tap(.medium)
                    player.play(t)
                }
            } label: {
                Label("Surprise Me", systemImage: "dice.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(Color(.secondarySystemGroupedBackground), in: .capsule)
            }
            .buttonStyle(RowPressStyle())
        }
        .disabled(player.tracks.isEmpty)
    }

    private var librarySummary: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your Library").font(.title3.bold()).padding(.leading, 4)
            HStack(spacing: 12) {
                LibraryStat(icon: "music.note", value: "\(player.tracks.count)", label: "Songs")
                LibraryStat(icon: "square.stack", value: "\(albums.count)", label: "Albums")
                LibraryStat(icon: "music.mic", value: "\(artists.count)", label: "Artists")
            }
            if index.scanning {
                HStack(spacing: 10) {
                    ProgressView(value: index.progress)
                        .tint(.pulse)
                    Text("Reading tags… \(Int(index.progress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                .padding(.horizontal, 4)
            }
        }
    }
}

private struct DailyPickCard: View {
    @Environment(Player.self) private var player
    let track: Track

    var body: some View {
        HStack(spacing: 14) {
            ArtworkView(url: track.url, size: 74, radius: 10)
            VStack(alignment: .leading, spacing: 4) {
                Text("SONG OF THE DAY")
                    .font(.caption2.weight(.heavy))
                    .tracking(1.1)
                    .foregroundStyle(.white.opacity(0.7))
                Text(track.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(track.artist.isEmpty ? "Unknown Artist" : track.artist)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button {
                Haptic.tap(.medium)
                player.play(track)
            } label: {
                Image(systemName: "play.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(.white.opacity(0.22), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Play Song of the Day")
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [.iconPink, .iconPurple],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topTrailing) {
                    Circle().fill(.white.opacity(0.1)).frame(width: 130, height: 130).offset(x: 42, y: -60)
                }
                .clipShape(.rect(cornerRadius: 24, style: .continuous))
        }
        .accessibilityElement(children: .combine)
    }
}

private struct RecentCard: View {
    @Environment(Player.self) private var player
    let track: Track
    let list: [Track]

    var body: some View {
        Button {
            if !MenuGuard.swallowTap() {
                Haptic.tap()
                player.play(track, in: list)
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ArtworkView(url: track.url, size: 96, radius: 10)
                Text(track.title).font(.caption.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                Text(track.artist).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(width: 96, alignment: .leading)
        }
        .buttonStyle(CardPressStyle())
    }
}

struct QuickTile: View {
    let icon: String
    let colors: [Color]
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            IconTile(systemImage: icon, colors: colors)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18, style: .continuous))
        .contentShape(.rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

/// A navigation row for a Settings card.
struct ExtraNavRow: View {
    let icon: String
    let colors: [Color]
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 14) {
            IconTile(systemImage: icon, colors: colors)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.primary)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Search

private struct BrowseSearch: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared
    @State private var store = PlaylistStore.shared
    let query: String

    private var q: String { query.trimmingCharacters(in: .whitespaces) }

    private var songs: [Track] {
        player.tracks.filter { t in
            t.title.localizedStandardContains(q)
                || t.artist.localizedStandardContains(q)
                || index.albumName(t).localizedStandardContains(q)
                || index.genreName(t).localizedStandardContains(q)
        }
    }

    private var albums: [AlbumGroup] {
        index.albums(player.tracks).filter {
            $0.title.localizedStandardContains(q) || $0.artist.localizedStandardContains(q)
        }
    }

    private var artists: [ArtistGroup] {
        index.artists(player.tracks).filter { $0.name.localizedStandardContains(q) }
    }

    private var genres: [GenreGroup] {
        index.genres(player.tracks).filter { $0.name.localizedStandardContains(q) }
    }

    private var playlists: [Playlist] {
        store.lists.filter { $0.name.localizedStandardContains(q) }
    }

    private var empty: Bool {
        songs.isEmpty && albums.isEmpty && artists.isEmpty && genres.isEmpty && playlists.isEmpty
    }

    var body: some View {
        List {
            if empty {
                ContentUnavailableView.search
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            if !songs.isEmpty {
                Section("Songs") {
                    ForEach(songs.prefix(40)) { t in
                        TrackRow(track: t, list: songs)
                    }
                }
            }
            if !albums.isEmpty {
                Section("Albums") {
                    ForEach(albums.prefix(10)) { a in
                        NavigationLink { AlbumDetailView(album: a) } label: {
                            resultRow(album: a)
                        }
                    }
                }
            }
            if !artists.isEmpty {
                Section("Artists") {
                    ForEach(artists.prefix(10)) { a in
                        NavigationLink { ArtistDetailView(artist: a) } label: {
                            HStack(spacing: 12) {
                                ArtworkView(url: a.tracks.first?.url, size: 44, radius: 22)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(a.name).foregroundStyle(.primary)
                                    Text(Fmt.songs(a.tracks.count)).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
            }
            if !genres.isEmpty {
                Section("Genres") {
                    ForEach(genres.prefix(10)) { g in
                        NavigationLink { GenreDetailView(genre: g) } label: {
                            Label(g.name, systemImage: "guitars")
                                .foregroundStyle(.primary)
                        }
                    }
                }
            }
            if !playlists.isEmpty {
                Section("Playlists") {
                    ForEach(playlists) { p in
                        NavigationLink { PlaylistDetailView(id: p.id) } label: {
                            Label(p.name, systemImage: "music.note.list")
                                .foregroundStyle(.primary)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
    }

    private func resultRow(album: AlbumGroup) -> some View {
        HStack(spacing: 12) {
            ArtworkView(url: album.tracks.first?.url, size: 44, radius: 6)
            VStack(alignment: .leading, spacing: 1) {
                Text(album.title).foregroundStyle(.primary).lineLimit(1)
                Text(album.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(.vertical, 3)
    }
}

// MARK: - Albums

enum AlbumSort: String, CaseIterable, Identifiable {
    case title, artist, year, recent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .title: return "Title"
        case .artist: return "Artist"
        case .year: return "Year"
        case .recent: return "Recently Added"
        }
    }

    func apply(_ albums: [AlbumGroup]) -> [AlbumGroup] {
        switch self {
        case .title:
            return albums
        case .artist:
            return albums.sorted {
                let c = $0.artist.localizedStandardCompare($1.artist)
                return c == .orderedSame ? $0.title.localizedStandardCompare($1.title) == .orderedAscending : c == .orderedAscending
            }
        case .year:
            return albums.sorted {
                if $0.year != $1.year { return $0.year > $1.year }
                return $0.title.localizedStandardCompare($1.title) == .orderedAscending
            }
        case .recent:
            return albums.sorted {
                let a = $0.tracks.map(\.added).max() ?? .distantPast
                let b = $1.tracks.map(\.added).max() ?? .distantPast
                return a > b
            }
        }
    }
}

struct AlbumsView: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared
    @AppStorage("albumSort") private var sort = AlbumSort.title
    @State private var query = ""

    private var albums: [AlbumGroup] {
        var list = index.albums(player.tracks)
        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
            list = list.filter {
                $0.title.localizedStandardContains(query) || $0.artist.localizedStandardContains(query)
            }
        }
        return sort.apply(list)
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
                      spacing: 20) {
                ForEach(albums) { a in
                    NavigationLink { AlbumDetailView(album: a) } label: {
                        AlbumGridCard(album: a)
                    }
                    .buttonStyle(CardPressStyle())
                }
            }
            .padding(18)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Albums")
        .searchable(text: $query, prompt: "Albums")
        .toolbar {
            ToolbarItem {
                Menu {
                    Picker("Sort Albums", selection: $sort) {
                        ForEach(AlbumSort.allCases) { Text($0.title).tag($0) }
                    }
                } label: {
                    Label("Sort", systemImage: "arrow.up.arrow.down")
                }
            }
        }
        .task { index.scan(player.tracks) }
    }
}

struct AlbumCard: View {
    let album: AlbumGroup
    let size: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ArtworkView(url: album.tracks.first?.url, size: size, radius: 10)
            Text(album.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
            Text(album.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(width: size, alignment: .leading)
    }
}

private struct AlbumGridCard: View {
    let album: AlbumGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { g in
                ArtworkView(url: album.tracks.first?.url, size: g.size.width, radius: 10)
            }
            .aspectRatio(1, contentMode: .fit)
            Text(album.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
            Text(album.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

struct AlbumDetailView: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared
    let album: AlbumGroup

    private var tracks: [Track] {
        let byName = Dictionary(player.tracks.map { ($0.url.lastPathComponent, $0) }, uniquingKeysWith: { a, _ in a })
        return album.tracks.compactMap { byName[$0.url.lastPathComponent] }
    }

    var body: some View {
        TrackListWithHeader(tracks: tracks) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .bottom, spacing: 16) {
                    ArtworkView(url: tracks.first?.url ?? album.tracks.first?.url, size: 124, radius: 12)
                        .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(album.title).font(.title3.bold()).lineLimit(2)
                        Text(album.artist).foregroundStyle(.secondary).lineLimit(1)
                        Text(albumMeta).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 12) {
                    Button {
                        Haptic.tap(.medium)
                        player.playAll(tracks, shuffled: false)
                    } label: {
                        SongList.BigButtonLabel(title: "Play", icon: "play.fill")
                    }
                    .buttonStyle(RowPressStyle())
                    Button {
                        Haptic.tap(.medium)
                        player.playAll(tracks, shuffled: true)
                    } label: {
                        SongList.BigButtonLabel(title: "Shuffle", icon: "shuffle")
                    }
                    .buttonStyle(RowPressStyle())
                    if let first = tracks.first {
                        NavigationLink {
                            CoverPickerView(track: first, targets: tracks)
                        } label: {
                            Image(systemName: "photo")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .frame(width: 48, height: 48)
                                .background(Color(.secondarySystemBackground), in: .circle)
                        }
                        .accessibilityLabel("Set Album Cover")
                    }
                }
            }
        }
        .navigationTitle(album.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { index.scan(player.tracks) }
    }

    private var albumMeta: String {
        var parts: [String] = []
        if album.year > 0 { parts.append(String(album.year)) }
        parts.append(Fmt.songs(tracks.count))
        let d = tracks.reduce(0) { $0 + index.duration($1) }
        if d > 0 { parts.append(Fmt.total(d)) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Artists

struct ArtistsView: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared

    private var artists: [ArtistGroup] { index.artists(player.tracks) }

    var body: some View {
        List {
            ForEach(artists) { a in
                NavigationLink { ArtistDetailView(artist: a) } label: {
                    HStack(spacing: 12) {
                        ArtworkView(url: a.tracks.first?.url, size: 46, radius: 23)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.name).foregroundStyle(.primary)
                            Text(Fmt.songs(a.tracks.count)).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 3)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Artists")
        .overlay {
            if artists.isEmpty {
                ContentUnavailableView("No Artists", systemImage: "music.mic",
                                       description: Text("Add songs and their artists show up here."))
            }
        }
        .task { index.scan(player.tracks) }
    }
}

struct ArtistDetailView: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared
    let artist: ArtistGroup

    private var tracks: [Track] {
        let byName = Dictionary(player.tracks.map { ($0.url.lastPathComponent, $0) }, uniquingKeysWith: { a, _ in a })
        return artist.tracks.compactMap { byName[$0.url.lastPathComponent] }
    }

    var body: some View {
        TrackListWithHeader(tracks: tracks) {
            VStack(spacing: 14) {
                ArtworkView(url: tracks.first?.url, size: 140, radius: 70)
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
                VStack(spacing: 4) {
                    Text(artist.name).font(.title2.bold()).multilineTextAlignment(.center)
                    Text("\(Fmt.songs(tracks.count)) · \(Fmt.total(tracks.reduce(0) { $0 + index.duration($1) }))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    Button {
                        Haptic.tap(.medium)
                        player.playAll(tracks, shuffled: false)
                    } label: {
                        SongList.BigButtonLabel(title: "Play", icon: "play.fill")
                    }
                    .buttonStyle(RowPressStyle())
                    Button {
                        Haptic.tap(.medium)
                        player.playAll(tracks, shuffled: true)
                    } label: {
                        SongList.BigButtonLabel(title: "Shuffle", icon: "shuffle")
                    }
                    .buttonStyle(RowPressStyle())
                }
            }
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(artist.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { index.scan(player.tracks) }
    }
}

// MARK: - Genres

struct GenresView: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared

    private var genres: [GenreGroup] { index.genres(player.tracks) }

    var body: some View {
        List {
            ForEach(genres) { g in
                NavigationLink { GenreDetailView(genre: g) } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(LinearGradient(colors: [.iconPink, .iconPurple],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                            Image(systemName: "guitars.fill").font(.footnote).foregroundStyle(.white)
                        }
                        .frame(width: 36, height: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(g.name).foregroundStyle(.primary)
                            Text(Fmt.songs(g.tracks.count)).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 3)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Genres")
        .overlay {
            if genres.isEmpty {
                ContentUnavailableView("No Genres", systemImage: "guitars",
                                       description: Text("Genres come from the tags inside your songs."))
            }
        }
        .task { index.scan(player.tracks) }
    }
}

struct GenreDetailView: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared
    let genre: GenreGroup

    private var tracks: [Track] {
        let byName = Dictionary(player.tracks.map { ($0.url.lastPathComponent, $0) }, uniquingKeysWith: { a, _ in a })
        return genre.tracks.compactMap { byName[$0.url.lastPathComponent] }
    }

    var body: some View {
        TrackListWithHeader(tracks: tracks) {
            VStack(spacing: 10) {
                ZStack {
                    Circle().fill(LinearGradient(colors: [.iconPink, .iconPurple],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: "guitars.fill").font(.title2).foregroundStyle(.white)
                }
                .frame(width: 88, height: 88)
                Text(genre.name).font(.title2.bold())
                Text("\(Fmt.songs(tracks.count)) · \(Fmt.total(tracks.reduce(0) { $0 + index.duration($1) }))")
                    .font(.footnote).foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    Button {
                        Haptic.tap(.medium)
                        player.playAll(tracks, shuffled: false)
                    } label: {
                        SongList.BigButtonLabel(title: "Play", icon: "play.fill")
                    }
                    .buttonStyle(RowPressStyle())
                    Button {
                        Haptic.tap(.medium)
                        player.playAll(tracks, shuffled: true)
                    } label: {
                        SongList.BigButtonLabel(title: "Shuffle", icon: "shuffle")
                    }
                    .buttonStyle(RowPressStyle())
                }
            }
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(genre.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { index.scan(player.tracks) }
    }
}

// MARK: - Song lists

/// A plain list of songs with an optional header, and the same row actions as the Library.
struct TrackListWithHeader<Header: View>: View {
    @Environment(Player.self) private var player
    let tracks: [Track]
    @ViewBuilder let header: Header

    init(tracks: [Track], @ViewBuilder header: () -> Header) {
        self.tracks = tracks
        self.header = header()
    }

    var body: some View {
        Group {
            if tracks.isEmpty {
                ContentUnavailableView("Nothing Here", systemImage: "music.note")
            } else {
                List {
                    Section {
                        header
                            .listRowInsets(EdgeInsets(top: 10, leading: 18, bottom: 18, trailing: 18))
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                    ForEach(tracks) { t in
                        TrackRow(track: t, list: tracks)
                            .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 14))
                            .contextMenu { TrackActions(track: t) }
                            .tint(.primary)
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
                                    player.playNext(t)
                                    Haptic.success()
                                }
                                .tint(Color(red: 0.42, green: 0.47, blue: 0.96))
                            }
                            .swipeActions(edge: .trailing) {
                                Button("Delete", systemImage: "trash") { player.pendingDelete = t }
                                    .tint(.red)
                            }
                    }
                }
                .listStyle(.plain)
            }
        }
    }
}

struct FavoritesView: View {
    @Environment(Player.self) private var player

    var body: some View {
        SongList(tracks: player.tracks.filter { player.isFavorite($0) }, empty: .favorites)
            .navigationTitle("Favorites")
    }
}

struct RecentlyAddedView: View {
    @Environment(Player.self) private var player

    var body: some View {
        SongList(tracks: player.tracks.sorted { $0.added > $1.added }, empty: .library)
            .navigationTitle("Recently Added")
    }
}

struct RecentlyPlayedView: View {
    @Environment(Player.self) private var player

    private var tracks: [Track] {
        let byName = Dictionary(player.tracks.map { ($0.url.lastPathComponent, $0) }, uniquingKeysWith: { a, _ in a })
        return player.stats.lastPlayed.sorted { $0.value > $1.value }.compactMap { byName[$0.key] }
    }

    var body: some View {
        Group {
            if tracks.isEmpty {
                ContentUnavailableView("Nothing Played Yet", systemImage: "clock.arrow.circlepath",
                                       description: Text("Songs you play show up here."))
            } else {
                SongList(tracks: tracks, empty: .library)
            }
        }
        .navigationTitle("Recently Played")
    }
}

struct MostPlayedView: View {
    @Environment(Player.self) private var player

    private var tracks: [Track] {
        player.tracks
            .filter { (player.stats.songPlays[$0.url.lastPathComponent] ?? 0) > 0 }
            .sorted {
                (player.stats.songPlays[$0.url.lastPathComponent] ?? 0, player.stats.songs[$0.url.lastPathComponent] ?? 0)
                    > (player.stats.songPlays[$1.url.lastPathComponent] ?? 0, player.stats.songs[$1.url.lastPathComponent] ?? 0)
            }
    }

    var body: some View {
        Group {
            if tracks.isEmpty {
                ContentUnavailableView("No Plays Yet", systemImage: "flame",
                                       description: Text("A play counts after 30 seconds of a song."))
            } else {
                SongList(tracks: tracks, empty: .library)
            }
        }
        .navigationTitle("Most Played")
    }
}

struct HistoryView: View {
    @Environment(Player.self) private var player

    private struct Day: Identifiable {
        let id: Date
        let tracks: [Track]
    }

    private var days: [Day] {
        let byName = Dictionary(player.tracks.map { ($0.url.lastPathComponent, $0) }, uniquingKeysWith: { a, _ in a })
        var groups: [Date: [Track]] = [:]
        for (name, date) in player.stats.lastPlayed {
            guard let t = byName[name] else { continue }
            let day = Calendar.current.startOfDay(for: date)
            groups[day, default: []].append(t)
        }
        return groups.map { date, ts in
            Day(id: date, tracks: ts.sorted { a, b in
                (player.stats.lastPlayed[a.url.lastPathComponent] ?? .distantPast)
                    > (player.stats.lastPlayed[b.url.lastPathComponent] ?? .distantPast)
            })
        }
        .sorted { $0.id > $1.id }
    }

    var body: some View {
        Group {
            if days.isEmpty {
                ContentUnavailableView("No History", systemImage: "clock",
                                       description: Text("Your last played songs are listed here."))
            } else {
                List {
                    ForEach(days) { day in
                        Section(header: Text(dayTitle(day.id))) {
                            ForEach(day.tracks) { t in
                                Button {
                                    if !MenuGuard.swallowTap() {
                                        Haptic.tap()
                                        player.play(t, in: day.tracks)
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        ArtworkView(url: t.url, size: 44, radius: 6)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(t.title).foregroundStyle(.primary).lineLimit(1)
                                            Text(t.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                        if let date = player.stats.lastPlayed[t.url.lastPathComponent] {
                                            Text(date.formatted(date: .omitted, time: .shortened))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .padding(.vertical, 2)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("History")
    }

    private func dayTitle(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(date: .complete, time: .omitted)
    }
}
