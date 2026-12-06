import SwiftUI
import UniformTypeIdentifiers

// MARK: - Playlists

struct PlaylistsView: View {
    @Environment(Player.self) private var player
    @State private var store = PlaylistStore.shared
    @State private var creating = false
    @State private var importing = false
    @State private var importFailed = false

    private var m3uTypes: [UTType] {
        var types: [UTType] = []
        if let t = UTType(filenameExtension: "m3u") { types.append(t) }
        if let t = UTType(filenameExtension: "m3u8") { types.append(t) }
        types.append(.plainText)
        return types
    }

    var body: some View {
        List {
            Section("Smart Playlists") {
                ForEach(SmartList.allCases) { smart in
                    NavigationLink { SmartListView(smart: smart) } label: {
                        HStack(spacing: 12) {
                            IconTile(systemImage: smart.icon, colors: smart.colors)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(smart.title).foregroundStyle(.primary)
                                Text(Fmt.songs(smart.tracks(player).count))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }

            Section {
                if store.lists.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("No playlists yet").font(.headline)
                        Text("Tap + to make one, then add songs from any song's ⋯ menu.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                ForEach(store.lists) { p in
                    NavigationLink { PlaylistDetailView(id: p.id) } label: {
                        PlaylistRow(playlist: p, tracks: store.tracks(p.id, all: player.tracks))
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            store.delete(p.id)
                            Haptic.warning()
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            } header: {
                Text("My Playlists")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Playlists")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("New Playlist", systemImage: "plus") { creating = true }
                    Button("Import M3U Playlist", systemImage: "square.and.arrow.down") { importing = true }
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $creating) { NewPlaylistSheet() }
        .fileImporter(isPresented: $importing, allowedContentTypes: m3uTypes) { result in
            guard case .success(let url) = result else { return }
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else {
                importFailed = true
                return
            }
            let list = M3U.playlist(from: text,
                                    name: url.deletingPathExtension().lastPathComponent,
                                    tracks: player.tracks)
            guard !list.songs.isEmpty else {
                importFailed = true
                return
            }
            store.importLists([list], merge: true)
            Haptic.success()
        }
        .alert("Couldn't Read Playlist", isPresented: $importFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("That file isn't an M3U playlist with songs from your library.")
        }
    }
}

struct SmartListView: View {
    @Environment(Player.self) private var player
    let smart: SmartList

    var body: some View {
        let tracks = smart.tracks(player)
        Group {
            if tracks.isEmpty {
                ContentUnavailableView("Nothing Here", systemImage: smart.icon,
                                       description: Text("Songs that fit show up here automatically."))
            } else {
                SongList(tracks: tracks, empty: .library)
            }
        }
        .navigationTitle(smart.title)
    }
}

struct NewPlaylistSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var store = PlaylistStore.shared
    @State private var name = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Name") {
                    TextField("New Playlist", text: $name)
                }
                Section {
                    LabeledContent("Playlists", value: "\(store.lists.count)")
                }
            }
            .navigationTitle("New Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        store.create(name)
                        Haptic.success()
                        dismiss()
                    }
                }
            }
            .onAppear { name = "" }
        }
        .presentationDetents([.medium])
    }
}

struct PlaylistDetailView: View {
    @Environment(Player.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var store = PlaylistStore.shared
    @State private var index = TagIndex.shared
    @State private var renaming = false
    @State private var renameText = ""
    @State private var adding = false
    @State private var confirmDelete = false
    @State private var shareURL: URL?

    let id: UUID

    private var tracks: [Track] {
        store.tracks(id, all: player.tracks)
    }

    private var duration: Double {
        tracks.reduce(0) { $0 + index.duration($1) }
    }

    var body: some View {
        Group {
            if let p = store.playlist(id) {
                if tracks.isEmpty {
                    ContentUnavailableView("Empty Playlist", systemImage: "music.note.list",
                                           description: Text("Add songs with the button below."))
                        .overlay(alignment: .bottom) {
                            Button("Add Songs", systemImage: "plus") { adding = true }
                                .buttonStyle(.borderedProminent)
                                .padding(.bottom, 40)
                        }
                        .navigationTitle(p.name)
                } else {
                    List {
                        Section {
                            header(p)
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
                        }
                        .onDelete { offsets in
                            store.remove(at: offsets, from: id, visible: tracks)
                            Haptic.warning()
                        }
                        .onMove { from, to in
                            store.move(id, from: from, to: to)
                        }
                    }
                    .listStyle(.plain)
                    .navigationTitle(p.name)
                }
            } else {
                ContentUnavailableView("Playlist Deleted", systemImage: "trash")
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                EditButton()
                Menu {
                    Button("Add Songs", systemImage: "plus") { adding = true }
                    if let p = store.playlist(id) {
                        Button("Rename", systemImage: "pencil") {
                            renameText = p.name
                            renaming = true
                        }
                        Button("Duplicate", systemImage: "plus.square.on.square") {
                            store.duplicate(id)
                            Haptic.success()
                        }
                        if let shareURL {
                            ShareLink(item: shareURL) {
                                Label("Share M3U", systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                    Divider()
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Delete Playlist", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $adding) { AddSongsSheet(id: id) }
        .alert("Rename Playlist", isPresented: $renaming) {
            TextField("Name", text: $renameText)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                store.rename(id, to: renameText)
                Haptic.success()
            }
        }
        .confirmationDialog("Delete Playlist?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Playlist", role: .destructive) {
                store.delete(id)
                Haptic.warning()
                dismiss()
            }
        } message: {
            Text("The songs stay in your library.")
        }
        .task(id: "\(store.playlist(id)?.name ?? "")|\(tracks.map { $0.url.lastPathComponent }.joined(separator: ","))") {
            index.scan(player.tracks)
            let name = store.playlist(id)?.name ?? "Playlist"
            shareURL = Exports.writeM3U(name: name, tracks: tracks, index: index)
        }
    }

    private func header(_ p: Playlist) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom, spacing: 16) {
                PlaylistCover(playlist: p, tracks: tracks, size: 118)
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
                VStack(alignment: .leading, spacing: 4) {
                    Text(p.name).font(.title3.bold()).lineLimit(2)
                    Text("\(Fmt.songs(tracks.count))\(duration > 0 ? " · " + Fmt.total(duration) : "")")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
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
                Button {
                    adding = true
                } label: {
                    Image(systemName: "plus")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .frame(width: 48, height: 48)
                        .background(Color(.secondarySystemBackground), in: .circle)
                }
                .accessibilityLabel("Add Songs")
            }
        }
    }
}

struct PlaylistRow: View {
    let playlist: Playlist
    let tracks: [Track]

    var body: some View {
        HStack(spacing: 12) {
            PlaylistCover(playlist: playlist, tracks: tracks, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(playlist.name).foregroundStyle(.primary).lineLimit(1)
                Text(Fmt.songs(tracks.count)).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
    }
}

/// A playlist in a horizontal row on Browse.
struct PlaylistCard: View {
    let playlist: Playlist
    let tracks: [Track]
    let size: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PlaylistCover(playlist: playlist, tracks: tracks, size: size)
            Text(playlist.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
            Text(Fmt.songs(tracks.count)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(width: size, alignment: .leading)
    }
}

struct PlaylistCover: View {
    let playlist: Playlist
    let tracks: [Track]
    let size: CGFloat

    var body: some View {
        Group {
            if tracks.count >= 4 {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        cell(0)
                        cell(1)
                    }
                    HStack(spacing: 0) {
                        cell(2)
                        cell(3)
                    }
                }
                .clipShape(.rect(cornerRadius: size > 60 ? 10 : 6))
            } else if let first = tracks.first {
                ArtworkView(url: first.url, size: size, radius: size > 60 ? 10 : 6)
            } else {
                ZStack {
                    LinearGradient(colors: [.iconPink, .iconPurple],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "music.note.list")
                        .font(.system(size: size * 0.3, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: size, height: size)
                .clipShape(.rect(cornerRadius: size > 60 ? 10 : 6))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func cell(_ i: Int) -> some View {
        ArtworkView(url: tracks[i].url, size: size / 2, radius: 0)
    }
}

struct AddSongsSheet: View {
    @Environment(Player.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var store = PlaylistStore.shared
    @State private var query = ""

    let id: UUID

    private var songs: [Track] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return player.tracks }
        return player.tracks.filter {
            $0.title.localizedStandardContains(q) || $0.artist.localizedStandardContains(q)
        }
    }

    var body: some View {
        NavigationStack {
            List(songs) { t in
                Button {
                    if store.contains(t, in: id) {
                        store.remove(t, from: id)
                        Haptic.tap()
                    } else {
                        store.add(t, to: id)
                        Haptic.select()
                    }
                } label: {
                    HStack(spacing: 12) {
                        ArtworkView(url: t.url, size: 42, radius: 5)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(t.title).foregroundStyle(.primary).lineLimit(1)
                            Text(t.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: store.contains(t, in: id) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(store.contains(t, in: id) ? Color.pulse : Color.secondary)
                    }
                    .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain)
            .searchable(text: $query, prompt: "Songs")
            .navigationTitle("Add Songs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
    }
}
